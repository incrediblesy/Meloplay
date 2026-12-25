import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:meloplay/src/core/l10n/translations/translations.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/playback/engine/audio_handler.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/playback/engine/just_audio_equalizer.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/playback/engine/playback_accounting.dart';
import 'package:meloplay/src/features/playback/engine/playback_checkpoint.dart';
import 'package:meloplay/src/features/playback/engine/playback_constants.dart';
import 'package:meloplay/src/features/playback/engine/playback_focus.dart';
import 'package:meloplay/src/features/playback/engine/playback_queue_operations.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_spool.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/features/playback/engine/audio_source_mapper.dart';
import 'package:meloplay/src/features/playback/engine/replay_gain_coordinator.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';

class JustAudioPlayer implements MusicPlayer {
  JustAudioPlayer({
    required AppStorage storage,
    required SongRepository songRepository,
    AudioPlayer? player,
    AndroidEqualizer? equalizer,
    Future<ReplayGainTags?> Function(String path)? readReplayGain,
    Duration Function()? accountingMonotonicNow,
    DateTime Function()? accountingCalendarNow,
    PlaybackActivitySpool? activitySpool,
  }) : _storage = storage,
       _checkpoint = PlaybackCheckpoint(storage),
       _songRepository = songRepository,
       _equalizer = equalizer ?? AndroidEqualizer(),
       _readReplayGain =
           readReplayGain ?? AudioMetadataReader.readReplayGainFromFile {
    _player =
        player ??
        AudioPlayer(
          audioPipeline: AudioPipeline(androidAudioEffects: [_equalizer]),
        );
    _equalizerController = JustAudioEqualizerController(
      storage: _storage,
      equalizer: _equalizer,
    );
    _replayGainCoordinator = ReplayGainCoordinator(
      readTags: _readReplayGain,
      currentTrack: _currentReplayGainTrack,
      onScaleChanged: _applyEffectiveVolume,
    );
    _accounting = PlaybackAccountingCoordinator(
      monotonicNow: accountingMonotonicNow,
      calendarNow: accountingCalendarNow,
      saveForRecovery: activitySpool?.save,
      pinActivity: activitySpool?.pin,
      unpinActivity: activitySpool?.unpin,
      onPersist:
          ({
            required activityId,
            required songId,
            required addedSeconds,
            required addedPlays,
            required now,
          }) => _songRepository.recordQualifiedPlayAndActivity(
            activityId: activityId,
            songId: songId,
            addedSeconds: addedSeconds,
            addedPlays: addedPlays,
            now: now,
          ),
      onError: (e, st) {
        unawaited(
          ErrorLogger.instance.recordError(
            e,
            st,
            context: 'PlaybackAccounting',
          ),
        );
      },
    );
  }

  final AppStorage _storage;
  final PlaybackCheckpoint _checkpoint;
  final SongRepository _songRepository;
  final AndroidEqualizer _equalizer;
  final Future<ReplayGainTags?> Function(String path) _readReplayGain;
  late final ReplayGainCoordinator _replayGainCoordinator;
  late final JustAudioEqualizerController _equalizerController;

  late final AudioPlayer _player;
  Future<void>? _initFuture;
  Future<void>? _disposeFuture;
  bool _resourcesDisposed = false;
  Future<void>? _audioServiceFuture;
  MeloplayAudioHandler? _audioHandler;
  List<SongModel> _currentPlaylist = [];
  final StreamController<List<SongModel>> _queueController =
      StreamController<List<SongModel>>.broadcast();
  StreamSubscription<int?>? _recentTrackSub;
  StreamSubscription<bool>? _playingCountSub;
  StreamSubscription<Duration>? _positionPersistSub;
  StreamSubscription<Set<String>>? _favoritesSub;
  StreamSubscription<ProcessingState>? _processingStateSub;
  DateTime _lastPositionSaveTime = DateTime.fromMillisecondsSinceEpoch(0);
  String? _lastRecentSongId;
  late final PlaybackAccountingCoordinator _accounting;
  bool _isLoadingSequence = false;
  bool _hasUserLoaded = false;
  int? _restoredIndex;
  Duration? _restoredPosition;
  int _volumeRampEpoch = 0;
  int _playbackCommandEpoch = 0;
  bool _isMutatingQueue = false;
  int _loadGeneration = 0;
  double _targetVolume = 1.0;
  bool _isDucked = false;
  final _focus = PlaybackFocus();
  final _queueOperations = PlaybackQueueOperations();
  final List<({SongModel song, int? previousPlayableId, int? nextPlayableId})>
  _preservedUnavailableEntries = [];

  PlaybackQueueOperations get queueOperations => _queueOperations;

  Future<T> _runSerializedQueueOp<T>(Future<T> Function() op) =>
      _queueOperations.run(op);

  double get _effectiveVolume {
    final normalized = (_targetVolume * _replayGainCoordinator.scale).clamp(
      0.0,
      1.0,
    );
    return _isDucked ? (normalized * 0.3).clamp(0.0, normalized) : normalized;
  }

  void _applyEffectiveVolume() {
    _volumeRampEpoch++;
    unawaited(_player.setVolume(_effectiveVolume).catchError((_) {}));
  }

  /// Invalidates cached ReplayGain metadata (e.g. after tag editing or rescan).
  void invalidateReplayGainCache([String? filePath]) {
    _replayGainCoordinator.invalidate(filePath);
    final current = _currentReplayGainTrack();
    if (filePath == null || current?.path == filePath) {
      _replayGainCoordinator.refresh();
    }
  }

  ReplayGainTrack? _currentReplayGainTrack() {
    final idx = currentSongIndex;
    if (idx == null || idx < 0 || idx >= _currentPlaylist.length) {
      return null;
    }
    final song = _currentPlaylist[idx];
    return (id: song.id, path: song.data);
  }

  // ==================== CONVERTER METHODS ====================

  List<AudioSource> _convertToAudioSources(List<SongModel> songs) {
    final sources = <AudioSource>[];
    for (final song in songs) {
      final source = _convertSingleToAudioSource(song);
      if (source != null) {
        sources.add(source);
      }
    }
    return sources;
  }

  AudioSource? _convertSingleToAudioSource(SongModel song) {
    return AudioSourceMapper.sourceFor(song);
  }

  void _syncHandlerQueue({int? currentIndex}) {
    final items = _currentPlaylist.map(getMediaItemFromSong).toList();
    _audioHandler?.updateQueueItems(items, currentIndex: currentIndex);
  }

  // ==================== QUEUE (PLAYLIST) METHODS ====================

  @override
  List<SongModel> get queue => List.unmodifiable(_currentPlaylist);

  @override
  Stream<List<SongModel>> get queueStream => _queueController.stream;

  @override
  int get queueSize => _currentPlaylist.length;

  @override
  Future<void> addToQueue(SongModel song) => _runSerializedQueueOp(() async {
    final existingIndex = _currentPlaylist.indexWhere((s) => s.id == song.id);

    if (existingIndex != -1) {
      await _moveInQueueUnlocked(existingIndex, _currentPlaylist.length - 1);
      return;
    }

    final newSource = _convertSingleToAudioSource(song);
    if (newSource == null) return;

    await _player.addAudioSource(newSource);
    _currentPlaylist.add(song);
    _queueController.add(List.unmodifiable(_currentPlaylist));
    _syncHandlerQueue();
    await savePlaylist();
  });

  @override
  Future<void> addToQueueNext(
    SongModel song,
  ) => _runSerializedQueueOp(() async {
    final currentIdx = _player.currentIndex;
    if (currentIdx == null) {
      final existingIndex = _currentPlaylist.indexWhere((s) => s.id == song.id);
      if (existingIndex != -1) {
        await _moveInQueueUnlocked(existingIndex, _currentPlaylist.length - 1);
        return;
      }
      final newSource = _convertSingleToAudioSource(song);
      if (newSource == null) return;
      await _player.addAudioSource(newSource);
      _currentPlaylist.add(song);
      _queueController.add(List.unmodifiable(_currentPlaylist));
      _syncHandlerQueue();
      await savePlaylist();
      return;
    }

    final insertIndex = (currentIdx + 1).clamp(0, _currentPlaylist.length);
    final existingIndex = _currentPlaylist.indexWhere((s) => s.id == song.id);

    if (existingIndex != -1) {
      if (existingIndex == currentIdx) return;

      final targetIndex = existingIndex < insertIndex
          ? insertIndex - 1
          : insertIndex;
      await _moveInQueueUnlocked(existingIndex, targetIndex);
      return;
    }

    final newSource = _convertSingleToAudioSource(song);
    if (newSource == null) return;

    await _player.insertAudioSource(insertIndex, newSource);
    _currentPlaylist.insert(insertIndex, song);
    _queueController.add(List.unmodifiable(_currentPlaylist));
    _syncHandlerQueue();
    await savePlaylist();
  });

  /// Reconciles [_currentPlaylist] with the engine's actual sequence when an
  /// underlying [AudioPlayer] queue mutation throws, preventing UI/engine drift
  /// on partial failures.
  void _reconcileQueueFromEngine() {
    try {
      final sequence = _player.sequence;
      if (sequence.isEmpty && _currentPlaylist.isEmpty) return;
      final byId = <String, SongModel>{
        for (final song in _currentPlaylist) song.id.toString(): song,
      };
      final reconciled = <SongModel>[];
      for (final source in sequence) {
        final tag = source.tag;
        if (tag is MediaItem) {
          final existing = byId[tag.id];
          if (existing != null) {
            reconciled.add(existing);
          }
        }
      }
      if (reconciled.length == sequence.length) {
        _currentPlaylist = reconciled;
        _queueController.add(List.unmodifiable(_currentPlaylist));
        _syncHandlerQueue();
      }
    } catch (_) {
      // Headless/mocked AudioPlayer implementations may not populate sequence.
    }
  }

  Future<void> _removeFromQueueUnlocked(int index) async {
    if (index < 0 || index >= _currentPlaylist.length) return;

    _isMutatingQueue = true;
    try {
      try {
        await _player.removeAudioSourceAt(index);
      } catch (_) {
        _reconcileQueueFromEngine();
        rethrow;
      }
      _currentPlaylist.removeAt(index);
      _queueController.add(List.unmodifiable(_currentPlaylist));
      _syncHandlerQueue();
      await savePlaylist();
    } finally {
      _isMutatingQueue = false;
      _replayGainCoordinator.refresh();
      _syncPlaybackAccounting(_player.position);
    }
  }

  @override
  Future<void> removeFromQueue(int index) =>
      _runSerializedQueueOp(() => _removeFromQueueUnlocked(index));

  @override
  Future<void> removeSongById(int songId) => _runSerializedQueueOp(() async {
    final indices = <int>[
      for (var i = 0; i < _currentPlaylist.length; i++)
        if (_currentPlaylist[i].id == songId) i,
    ];
    if (indices.isEmpty) return;

    if (indices.contains(_player.currentIndex) &&
        _currentPlaylist.length == 1) {
      await _clearQueueUnlocked();
      return;
    }
    for (final index in indices.reversed) {
      if (index < _currentPlaylist.length) {
        await _removeFromQueueUnlocked(index);
      }
    }
  });

  Future<void> _moveInQueueUnlocked(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    if (oldIndex < 0 || oldIndex >= _currentPlaylist.length) return;
    if (newIndex < 0 || newIndex >= _currentPlaylist.length) return;

    _isMutatingQueue = true;
    try {
      try {
        await _player.moveAudioSource(oldIndex, newIndex);
      } catch (_) {
        _reconcileQueueFromEngine();
        rethrow;
      }
      final song = _currentPlaylist.removeAt(oldIndex);
      _currentPlaylist.insert(newIndex, song);
      _queueController.add(List.unmodifiable(_currentPlaylist));
      _syncHandlerQueue();
      await savePlaylist();
    } finally {
      _isMutatingQueue = false;
      _replayGainCoordinator.refresh();
      _syncPlaybackAccounting(_player.position);
    }
  }

  @override
  Future<void> moveInQueue(int oldIndex, int newIndex) =>
      _runSerializedQueueOp(() => _moveInQueueUnlocked(oldIndex, newIndex));

  Future<void> _clearQueueUnlocked() async {
    _accounting.flush(resetPlayCount: true);
    _loadGeneration++;
    _replayGainCoordinator.reset();
    _volumeRampEpoch++;
    await _player.stop();
    await _player.setAudioSources(const []);
    _currentPlaylist.clear();
    _preservedUnavailableEntries.clear();
    _queueController.add(const []);
    _syncHandlerQueue();
    await savePlaylist();
  }

  @override
  Future<void> clearQueue() => _runSerializedQueueOp(_clearQueueUnlocked);

  // ==================== INIT & LOAD METHODS ====================

  String _translateNotificationLabel(String key) {
    final code = _storage.getNullable<String>(HiveBox.localeKey);
    final languageCode = code == null || code.trim().isEmpty
        ? 'en'
        : code.trim();
    return translateKey(languageCode, key);
  }

  Future<void> _ensureAudioService() {
    return _audioServiceFuture ??= _initAudioService();
  }

  Future<void> _initAudioService() async {
    if (_audioHandler != null) return;
    final handler = MeloplayAudioHandler(
      _player,
      onPlay: play,
      onPause: pause,
      onStop: stop,
      onSeek: seek,
      onSkipToNext: seekToNext,
      onSkipToPrevious: _skipToPreviousWithRestart,
      onToggleFavorite: (songId) => _songRepository.toggleFavorite(songId),
      isFavorite: _songRepository.isFavorite,
      onSetLoopMode: setLoopMode,
      onSetShuffleMode: setShuffleModeEnabled,
      translate: _translateNotificationLabel,
    );
    try {
      _audioHandler = await AudioService.init(
        builder: () => handler,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.sy.meloplay.channel.audio',
          androidNotificationChannelName: 'Meloplay',
          androidNotificationIcon: 'drawable/ic_stat_meloplay',
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: false,
        ),
      );
    } catch (e) {
      // Allows headless/unit test environments or already-initialized engines
      _audioHandler = handler;
      if (kDebugMode) {
        debugPrint('AudioService.init fallback: $e');
      }
    }
  }

  @override
  Future<void> init() {
    if (_disposeFuture != null || _resourcesDisposed) {
      return Future<void>.error(StateError('The audio player is disposed.'));
    }
    return _initFuture ??= _doInit().catchError((Object e) {
      _initFuture = null;
      if (kDebugMode) {
        debugPrint('JustAudioPlayer.init error: $e');
      }
    });
  }

  Future<void> _doInit() async {
    await _ensureAudioService();

    await _recentTrackSub?.cancel();
    await _playingCountSub?.cancel();
    await _positionPersistSub?.cancel();
    await _focus.dispose();
    await _favoritesSub?.cancel();
    await _processingStateSub?.cancel();

    _recentTrackSub = _player.currentIndexStream.listen((_) {
      _recordCurrentTrackIfPlaying();
      _syncPlaybackAccounting(_player.position);
      if (!_isMutatingQueue) {
        _replayGainCoordinator.refresh();
        if (!_isLoadingSequence) {
          unawaited(_persistCheckpoint());
        }
      }
    });
    _playingCountSub = _player.playingStream.listen((_) {
      _recordCurrentTrackIfPlaying();
      _syncPlaybackAccounting(_player.position);
    });
    _processingStateSub = _player.processingStateStream.listen((state) {
      _syncPlaybackAccounting(_player.position);
      if (state == ProcessingState.completed &&
          _player.loopMode == LoopMode.off) {
        unawaited(pause());
      }
    });

    final savedLoopIndex = _storage.getNullable<int>(HiveBox.loopModeKey);
    if (savedLoopIndex != null &&
        savedLoopIndex >= 0 &&
        savedLoopIndex < LoopMode.values.length) {
      await _player.setLoopMode(LoopMode.values[savedLoopIndex]);
    }

    final savedShuffle = _storage.getNullable<bool>(HiveBox.shuffleModeKey);
    if (savedShuffle != null) {
      await _player.setShuffleModeEnabled(savedShuffle);
    }

    final savedReplayGainMode = _storage.getNullable<String>(
      HiveBox.replayGainModeKey,
    );
    _replayGainCoordinator.setMode(switch (savedReplayGainMode) {
      'track' => ReplayGainMode.track,
      'album' => ReplayGainMode.album,
      _ => ReplayGainMode.off,
    });

    final savedSkipSilence = _storage.getValue<bool>(
      HiveBox.skipSilenceKey,
      defaultValue: false,
    );
    try {
      await _player.setSkipSilenceEnabled(savedSkipSilence);
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'SkipSilenceRestore',
        ),
      );
    }

    _positionPersistSub = _player.positionStream.listen((pos) {
      _syncPlaybackAccounting(pos);
      if (!PlaybackAccountingCoordinator.isEffectivelyPlaying(
        songId: _currentSongIdOrNull(),
        isPlaying: _player.playing,
        processingState: _player.processingState,
        isLoadingSequence: _isLoadingSequence,
      )) {
        return;
      }
      final now = DateTime.now();
      if (now.difference(_lastPositionSaveTime).inSeconds >= 30) {
        _lastPositionSaveTime = now;
        _persistPlaybackPosition(pos);
      }
    });

    _favoritesSub = _songRepository.favoritesStream.listen(
      (_) => _audioHandler?.refreshPlaybackState(),
    );
    await _configureAudioSession();
    await _restoreEqualizerSettings();

    // Restore last played queue only if the user hasn't already tapped a song
    // during startup, and never let a corrupt/missing file abort init.
    if (_hasUserLoaded) return;
    try {
      final savedPlaylist = await loadPlaylist();
      if (_hasUserLoaded || savedPlaylist.isEmpty) return;

      final playableFlags = <bool>[
        for (final song in savedPlaylist)
          _convertSingleToAudioSource(song) != null,
      ];
      final playableSongs = <SongModel>[
        for (var i = 0; i < savedPlaylist.length; i++)
          if (playableFlags[i]) savedPlaylist[i],
      ];
      final preservedEntries =
          <({SongModel song, int? previousPlayableId, int? nextPlayableId})>[];
      for (var i = 0; i < savedPlaylist.length; i++) {
        if (playableFlags[i]) continue;
        int? previousId;
        int? nextId;
        for (var j = i - 1; j >= 0; j--) {
          if (playableFlags[j]) {
            previousId = savedPlaylist[j].id;
            break;
          }
        }
        for (var j = i + 1; j < savedPlaylist.length; j++) {
          if (playableFlags[j]) {
            nextId = savedPlaylist[j].id;
            break;
          }
        }
        preservedEntries.add((
          song: savedPlaylist[i],
          previousPlayableId: previousId,
          nextPlayableId: nextId,
        ));
      }
      final sources = _convertToAudioSources(playableSongs);
      if (sources.isEmpty) return;

      int initialIndex = 0;
      final savedTrackId = _checkpoint.savedTrackId;
      if (savedTrackId != null && savedTrackId.isNotEmpty) {
        final idx = playableSongs.indexWhere(
          (song) => song.id.toString() == savedTrackId,
        );
        if (idx >= 0) {
          initialIndex = idx;
        }
      } else {
        final lastPlayedSong = await _songRepository.getLastPlayedSong();
        if (_hasUserLoaded) return;
        if (lastPlayedSong != null) {
          final idx = playableSongs.indexWhere(
            (song) => song.id == lastPlayedSong.id,
          );
          if (idx >= 0) {
            initialIndex = idx;
          }
        }
      }
      final savedPos = _checkpoint.resumePosition(
        playableSongs[initialIndex],
        savedTrackId,
      );

      await _runSerializedQueueOp(() async {
        if (_hasUserLoaded) return;
        _restoredIndex = initialIndex;
        _restoredPosition = savedPos;
        try {
          await _player.setAudioSources(
            sources,
            initialIndex: initialIndex,
            initialPosition: savedPos,
            preload: true,
          );
          if (_hasUserLoaded) return;
          _currentPlaylist = playableSongs;
          _preservedUnavailableEntries
            ..clear()
            ..addAll(preservedEntries);
          _queueController.add(List.unmodifiable(_currentPlaylist));
          _syncHandlerQueue(currentIndex: initialIndex);
          _replayGainCoordinator.refresh();
        } finally {
          _restoredIndex = null;
          _restoredPosition = null;
        }
      });
    } catch (e) {
      _restoredIndex = null;
      _restoredPosition = null;
      if (!_hasUserLoaded) {
        _currentPlaylist = [];
        _queueController.add(const []);
      }
      if (kDebugMode) {
        debugPrint('Restore saved playlist skipped: $e');
      }
    }
  }

  Future<void> _configureAudioSession() => _focus.start(
    isPlaying: () => _player.playing,
    pause: pause,
    pauseForInterruption: _pauseForInterruption,
    play: play,
    setDucked: (ducked) {
      _isDucked = ducked;
      _applyEffectiveVolume();
    },
  );

  Future<void> _restoreEqualizerSettings() =>
      _equalizerController.restoreSettings();

  String? _currentSongIdOrNull() {
    final index = _player.currentIndex;
    if (index == null ||
        _currentPlaylist.isEmpty ||
        index < 0 ||
        index >= _currentPlaylist.length) {
      return null;
    }
    return _currentPlaylist[index].id.toString();
  }

  void _recordCurrentTrackIfPlaying() {
    if (_isMutatingQueue ||
        _isLoadingSequence ||
        !_player.playing ||
        _player.processingState != ProcessingState.ready) {
      return;
    }
    final index = _player.currentIndex;
    if (index != null &&
        _currentPlaylist.isNotEmpty &&
        index >= 0 &&
        index < _currentPlaylist.length) {
      final songId = _currentPlaylist[index].id.toString();
      if (songId == _lastRecentSongId) return;
      _lastRecentSongId = songId;
      unawaited(
        _songRepository.addToRecentlyPlayed(songId).catchError((
          Object e,
          StackTrace st,
        ) {
          unawaited(
            ErrorLogger.instance.recordError(
              e,
              st,
              context: 'AddToRecentlyPlayed',
            ),
          );
        }),
      );
    }
  }

  void _syncPlaybackAccounting(Duration position) {
    if (_isMutatingQueue) return;
    final index = _player.currentIndex;
    final hasValidIndex =
        index != null &&
        _currentPlaylist.isNotEmpty &&
        index >= 0 &&
        index < _currentPlaylist.length;
    final song = hasValidIndex ? _currentPlaylist[index] : null;
    final songId = song?.id.toString();
    final trackDuration =
        _player.duration ??
        (song != null && song.duration != null && song.duration! > 0
            ? Duration(milliseconds: song.duration!)
            : null);
    final sequence = _player.sequence;
    final instanceToken = hasValidIndex && index < sequence.length
        ? sequence[index]
        : null;
    _accounting.onPlaybackState(
      songId: songId,
      queueIndex: hasValidIndex ? index : null,
      playbackInstanceToken: instanceToken,
      isPlaying: _player.playing,
      processingState: _player.processingState,
      isLoadingSequence: _isLoadingSequence,
      position: position,
      trackDuration: trackDuration,
    );
  }

  @override
  Future<void> load(
    MediaItem mediaItem,
    List<SongModel> playlist, {
    bool play = true,
  }) {
    final generation = ++_loadGeneration;
    final commandEpoch = ++_playbackCommandEpoch;
    _hasUserLoaded = true;
    return _runSerializedQueueOp(() async {
      if (generation != _loadGeneration) return;
      _restoredIndex = null;
      _restoredPosition = null;
      await _ensureAudioService();
      if (generation != _loadGeneration) return;
      _isLoadingSequence = true;
      try {
        // Build validated track/source pairs once before mutating observable state.
        final validSongs = <SongModel>[];
        final sources = <AudioSource>[];
        for (final song in playlist) {
          final source = _convertSingleToAudioSource(song);
          if (source != null) {
            validSongs.add(song);
            sources.add(source);
          }
        }

        final initialIndex = validSongs.indexWhere(
          (song) => song.id.toString() == mediaItem.id,
        );
        final safeIndex = initialIndex >= 0 ? initialIndex : 0;

        if (sources.isNotEmpty) {
          await _player.setAudioSources(
            sources,
            initialIndex: safeIndex.clamp(0, sources.length - 1),
            initialPosition: Duration.zero,
          );
          unawaited(_restoreEqualizerSettings());
        } else {
          await _player.setAudioSources(const []);
        }

        if (generation != _loadGeneration) return;

        // Commit observable queue state ONLY after ExoPlayer confirms success.
        _currentPlaylist = validSongs;
        _preservedUnavailableEntries.clear();
        _queueController.add(List.unmodifiable(_currentPlaylist));
        _accounting.flush(resetPlayCount: true);
        if (play) {
          _lastRecentSongId = null;
        }

        _syncHandlerQueue(
          currentIndex: initialIndex >= 0 ? initialIndex : null,
        );
        await savePlaylist();
        _replayGainCoordinator.refresh();

        _isLoadingSequence = false;
        if (play &&
            sources.isNotEmpty &&
            generation == _loadGeneration &&
            commandEpoch == _playbackCommandEpoch) {
          _volumeRampEpoch++;
          try {
            await _player.setVolume(_effectiveVolume);
          } catch (error, stack) {
            unawaited(
              ErrorLogger.instance.recordError(
                error,
                stack,
                context: 'PlaybackVolume',
              ),
            );
          }
          if (commandEpoch != _playbackCommandEpoch ||
              generation != _loadGeneration) {
            return;
          }
          unawaited(_player.play());
          _recordCurrentTrackIfPlaying();
        }
      } catch (e) {
        _isLoadingSequence = false;
        if (kDebugMode) {
          debugPrint('Error loading playlist: $e');
        }
        rethrow;
      } finally {
        _isLoadingSequence = false;
      }
    });
  }

  List<SongModel> _queueForPersistence() {
    if (_preservedUnavailableEntries.isEmpty) {
      return List<SongModel>.of(_currentPlaylist);
    }
    final merged = List<SongModel>.of(_currentPlaylist);
    for (final entry in _preservedUnavailableEntries) {
      if (merged.any((song) => song.id == entry.song.id)) continue;
      var index = -1;
      if (entry.nextPlayableId != null) {
        index = merged.indexWhere((song) => song.id == entry.nextPlayableId);
      }
      if (index < 0 && entry.previousPlayableId != null) {
        final previous = merged.indexWhere(
          (song) => song.id == entry.previousPlayableId,
        );
        if (previous >= 0) index = previous + 1;
      }
      if (index < 0) index = merged.length;
      merged.insert(index, entry.song);
    }
    return merged;
  }

  @override
  Future<void> savePlaylist() => _checkpoint.saveQueue(_queueForPersistence());

  @override
  Future<List<SongModel>> loadPlaylist() async => _checkpoint.readQueue();

  // ==================== PLAYBACK CONTROL ====================

  Future<bool> _rampVolume(double from, double to) async {
    final epoch = ++_volumeRampEpoch;
    const steps = 5;
    const stepDelay = Duration(milliseconds: 24);
    for (var i = 1; i <= steps; i++) {
      if (epoch != _volumeRampEpoch) return false;
      final v = from + (to - from) * (i / steps);
      await _player.setVolume(v.clamp(0.0, 1.0));
      if (epoch != _volumeRampEpoch) return false;
      if (i < steps) await Future<void>.delayed(stepDelay);
      if (epoch != _volumeRampEpoch) return false;
    }
    return epoch == _volumeRampEpoch;
  }

  Future<void> _persistCheckpoint({
    Duration? position,
    bool includeTrack = true,
  }) async {
    try {
      if (includeTrack) {
        final idx = currentSongIndex;
        final trackId = idx != null && idx >= 0 && idx < _currentPlaylist.length
            ? _currentPlaylist[idx].id.toString()
            : _checkpoint.savedTrackId;
        await _checkpoint.saveCheckpoint(
          trackId: trackId,
          includeTrack: true,
          position: position ?? currentPosition,
        );
        return;
      }
      await _checkpoint.saveCheckpoint(
        includeTrack: false,
        position: position ?? currentPosition,
      );
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'PlaybackCheckpoint',
        ),
      );
    }
  }

  void _persistPlaybackPosition(Duration pos) {
    unawaited(_persistCheckpoint(position: pos));
  }

  void _persistCurrentSongSnapshot() {
    final idx = currentSongIndex;
    if (idx != null && idx >= 0 && idx < _currentPlaylist.length) {
      final songId = _currentPlaylist[idx].id.toString();
      unawaited(
        _songRepository.addToRecentlyPlayed(songId).catchError((
          Object error,
          StackTrace stack,
        ) {
          unawaited(
            ErrorLogger.instance.recordError(
              error,
              stack,
              context: 'AddToRecentlyPlayed',
            ),
          );
        }),
      );
      unawaited(_persistCheckpoint(includeTrack: true));
    }
  }

  @override
  Future<void> play() async {
    if (_currentPlaylist.isEmpty) return;
    final commandEpoch = ++_playbackCommandEpoch;
    _restoredIndex = null;
    _restoredPosition = null;
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
      if (commandEpoch != _playbackCommandEpoch) return;
    }
    final targetVol = _effectiveVolume;
    try {
      await _player.setVolume(0.0);
      if (commandEpoch != _playbackCommandEpoch) return;
      unawaited(_rampVolume(0.0, targetVol).catchError((_) => false));
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'PlaybackPlayVolume',
        ),
      );
    }
    if (commandEpoch != _playbackCommandEpoch) return;
    unawaited(_player.play());
  }

  @override
  Future<void> pause() async {
    _focus.cancelResume();
    await _pauseInternal();
  }

  Future<void> _pauseForInterruption() => _pauseInternal();

  Future<void> _pauseInternal() async {
    final commandEpoch = ++_playbackCommandEpoch;
    _accounting.flush();
    _persistCurrentSongSnapshot();
    await _persistCheckpoint();
    try {
      await _rampVolume(_effectiveVolume, 0.0);
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'PlaybackPauseRamp',
        ),
      );
    }
    if (commandEpoch != _playbackCommandEpoch) return;
    await _player.pause();
    _volumeRampEpoch++;
    try {
      await _player.setVolume(_effectiveVolume);
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'PlaybackPauseVolume',
        ),
      );
    }
  }

  @override
  Future<void> stop() async {
    final commandEpoch = ++_playbackCommandEpoch;
    _focus.cancelResume();
    _accounting.flush(resetPlayCount: true);
    _volumeRampEpoch++;
    _persistCurrentSongSnapshot();
    await _persistCheckpoint();
    if (commandEpoch != _playbackCommandEpoch) return;
    // Pause rather than resetting ExoPlayer to idle so the current track
    // index and resume position are preserved.
    await _player.pause();
  }

  @override
  Future<void> seek(Duration position, {int? index}) async {
    _restoredIndex = null;
    _restoredPosition = null;
    if (index != null) {
      await _player.seek(position, index: index);
    } else {
      await _player.seek(position);
    }
  }

  @override
  Future<void> seekToNext() async {
    if (_currentPlaylist.isEmpty) return;
    _restoredIndex = null;
    _restoredPosition = null;
    await _player.seekToNext();
  }

  @override
  Future<void> seekToPrevious() async {
    if (_currentPlaylist.isEmpty) return;
    _restoredIndex = null;
    _restoredPosition = null;
    if (_player.hasPrevious) {
      await _player.seekToPrevious();
    } else {
      await _player.seek(Duration.zero);
    }
  }

  Future<void> _skipToPreviousWithRestart() async {
    if (_currentPlaylist.isEmpty) return;
    if (currentPosition > PlaybackConstants.previousRestartThreshold) {
      await seek(Duration.zero);
      return;
    }
    await seekToPrevious();
  }

  // ==================== STREAMS ====================

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<Duration?> get duration => _player.durationStream;

  @override
  Stream<bool> get shuffleModeEnabled => _player.shuffleModeEnabledStream;

  @override
  Stream<LoopMode> get loopMode => _player.loopModeStream;

  @override
  Stream<bool> get playing => _player.playingStream;

  @override
  Stream<int?> get currentIndex => _player.currentIndexStream.where(
    (idx) => _restoredIndex == null || idx == _restoredIndex,
  );

  @override
  Stream<double> get speedStream => _player.speedStream;

  @override
  int? get currentSongIndex {
    if (_restoredIndex != null) {
      return _restoredIndex;
    }
    return _player.currentIndex;
  }

  @override
  MediaItem? get currentMediaItem {
    if (_restoredIndex != null &&
        _restoredIndex! >= 0 &&
        _restoredIndex! < _currentPlaylist.length) {
      return getMediaItemFromSong(_currentPlaylist[_restoredIndex!]);
    }
    final tag = _player.sequenceState.currentSource?.tag;
    if (tag is MediaItem) return tag;
    final idx = currentSongIndex;
    if (idx != null && idx >= 0 && idx < _currentPlaylist.length) {
      return getMediaItemFromSong(_currentPlaylist[idx]);
    }
    return null;
  }

  @override
  Duration get currentPosition {
    if (_restoredPosition != null && _player.position == Duration.zero) {
      return _restoredPosition!;
    }
    return _player.position;
  }

  @override
  Duration get currentDuration {
    final d = _player.duration;
    if (d != null && d > Duration.zero) return d;
    final idx = currentSongIndex;
    if (idx != null && idx >= 0 && idx < _currentPlaylist.length) {
      return Duration(milliseconds: _currentPlaylist[idx].duration ?? 0);
    }
    return Duration.zero;
  }

  @override
  bool get isPlaying => _player.playing;

  @override
  bool get isShuffleEnabled => _player.shuffleModeEnabled;

  @override
  LoopMode get currentLoopMode => _player.loopMode;

  @override
  Stream<SequenceState?> get sequenceState => _player.sequenceStateStream;

  @override
  Stream<ProcessingState> get processingStateStream =>
      _player.processingStateStream;

  // ==================== SETTINGS ====================

  @override
  Future<void> setVolume(double volume) {
    _volumeRampEpoch++;
    _targetVolume = volume.clamp(0.0, 1.0);
    return _player.setVolume(_effectiveVolume);
  }

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> setLoopMode(LoopMode loopMode) async {
    await _storage.setValue(HiveBox.loopModeKey, loopMode.index);
    await _player.setLoopMode(loopMode);
  }

  @override
  Future<void> setShuffleModeEnabled(bool enabled) async {
    await _storage.setValue(HiveBox.shuffleModeKey, enabled);
    await _player.setShuffleModeEnabled(enabled);
  }

  @override
  Future<void> setSkipSilenceEnabled(bool enabled) async {
    await _storage.setValue(HiveBox.skipSilenceKey, enabled);
    await _player.setSkipSilenceEnabled(enabled);
  }

  @override
  bool isSkipSilenceEnabled() {
    return _storage.getValue<bool>(HiveBox.skipSilenceKey, defaultValue: false);
  }

  @override
  ReplayGainMode get replayGainMode => _replayGainCoordinator.mode;

  @override
  Future<void> setReplayGainMode(ReplayGainMode mode) async {
    _replayGainCoordinator.setMode(mode);
    await _storage.setValue(HiveBox.replayGainModeKey, mode.name);
  }

  // ==================== EQUALIZER ====================

  @override
  Future<bool> isEqualizerEnabled() => _equalizerController.isEnabled();

  @override
  Future<void> setEqualizerEnabled(bool enabled) =>
      _equalizerController.setEnabled(enabled);

  @override
  Future<AndroidEqualizerParameters?> getEqualizerParameters() =>
      _equalizerController.getParameters();

  @override
  Future<void> setEqualizerBandLevel(int bandIndex, double gain) =>
      _equalizerController.setBandLevel(bandIndex, gain);

  @override
  Future<void> resetEqualizer() => _equalizerController.reset();

  // ==================== UTILITIES ====================

  @override
  MediaItem getMediaItemFromSong(SongModel song) {
    return AudioSourceMapper.mediaItemFor(song);
  }

  @override
  List<SongModel> get playlist => List.unmodifiable(_currentPlaylist);

  @override
  Future<void> setSequenceFromPlaylist(
    List<SongModel> playlist,
    SongModel lastPlayedSong,
  ) async {
    await load(getMediaItemFromSong(lastPlayedSong), playlist, play: false);
  }

  @override
  Future<void> dispose() => _disposeFuture ??= _dispose().whenComplete(() {
    if (_accounting.hasPendingActivity) _disposeFuture = null;
  });

  Future<void> _dispose() async {
    if (_resourcesDisposed) {
      await _accounting.flushAndDrain(resetPlayCount: true);
      return;
    }
    Object? failure;
    StackTrace? failureStack;
    Future<void> finish(Future<void>? Function() action) async {
      try {
        await action();
      } catch (error, stack) {
        failure ??= error;
        failureStack ??= stack;
      }
    }

    await finish(() => _initFuture);
    await finish(() => _audioServiceFuture);
    await finish(() => _recentTrackSub?.cancel());
    await finish(() => _playingCountSub?.cancel());
    await finish(() => _positionPersistSub?.cancel());
    await finish(_focus.dispose);
    await finish(() => _favoritesSub?.cancel());
    await finish(() => _processingStateSub?.cancel());
    await finish(() => _accounting.flushAndDrain(resetPlayCount: true));
    await finish(() => _audioHandler?.disposeHandler());
    await finish(_player.dispose);
    await finish(_queueController.close);
    _resourcesDisposed = true;
    if (failure case final error?) {
      Error.throwWithStackTrace(error, failureStack!);
    }
  }
}
