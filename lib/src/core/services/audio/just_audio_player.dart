import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/audio/audio_handler.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/audio/just_audio_equalizer.dart';
import 'package:meloplay/src/core/services/audio/music_player.dart';
import 'package:meloplay/src/core/services/audio/play_count_tracker.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';

class JustAudioPlayer implements MusicPlayer {
  JustAudioPlayer({
    required AppStorage storage,
    required SongRepository songRepository,
    AudioPlayer? player,
    AndroidEqualizer? equalizer,
  }) : _storage = storage,
       _songRepository = songRepository,
       _equalizer = equalizer ?? AndroidEqualizer() {
    _player =
        player ??
        AudioPlayer(
          audioPipeline: AudioPipeline(androidAudioEffects: [_equalizer]),
        );
    _equalizerController = JustAudioEqualizerController(
      storage: _storage,
      equalizer: _equalizer,
    );
  }

  final AppStorage _storage;
  final SongRepository _songRepository;
  final AndroidEqualizer _equalizer;
  late final JustAudioEqualizerController _equalizerController;

  late final AudioPlayer _player;
  Future<void>? _initFuture;
  Future<void>? _audioServiceFuture;
  MeloplayAudioHandler? _audioHandler;
  List<SongModel> _currentPlaylist = [];
  final StreamController<List<SongModel>> _queueController =
      StreamController<List<SongModel>>.broadcast();
  StreamSubscription<int?>? _recentTrackSub;
  StreamSubscription<bool>? _playingCountSub;
  StreamSubscription<Duration>? _positionPersistSub;
  StreamSubscription<void>? _becomingNoisySub;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<Set<String>>? _favoritesSub;
  StreamSubscription<ProcessingState>? _processingStateSub;
  DateTime _lastPositionSaveTime = DateTime.fromMillisecondsSinceEpoch(0);
  String? _lastRecentSongId;
  final PlayCountTracker _playCountTracker = PlayCountTracker();
  bool _isLoadingSequence = false;
  bool _hasUserLoaded = false;
  int? _restoredIndex;
  Duration? _restoredPosition;
  int _volumeRampEpoch = 0;
  double _targetVolume = 1.0;
  bool _isDucked = false;
  bool _resumeAfterInterruption = false;
  Future<void> _queueOpChain = Future<void>.value();

  /// Serializes queue mutations and loads so concurrent calls cannot interleave
  /// or leave observable queue state out of sync with ExoPlayer.
  Future<T> _runSerializedQueueOp<T>(Future<T> Function() op) {
    final completer = Completer<T>();
    _queueOpChain = _queueOpChain.then((_) async {
      try {
        completer.complete(await op());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  double get _effectiveVolume => _isDucked
      ? (_targetVolume * 0.3).clamp(0.0, _targetVolume)
      : _targetVolume;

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
    final rawUri = song.uri;
    if (rawUri == null || rawUri.isEmpty) return null;
    final parsedUri = Uri.tryParse(rawUri);
    if (parsedUri == null) return null;

    return AudioSource.uri(parsedUri, tag: getMediaItemFromSong(song));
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

  @override
  Future<void> removeFromQueue(int index) => _runSerializedQueueOp(() async {
    if (index < 0 || index >= _currentPlaylist.length) return;

    await _player.removeAudioSourceAt(index);
    _currentPlaylist.removeAt(index);
    _queueController.add(List.unmodifiable(_currentPlaylist));
    _syncHandlerQueue();
    await savePlaylist();
  });

  @override
  Future<void> removeSongById(int songId) async {
    final index = _currentPlaylist.indexWhere((s) => s.id == songId);
    if (index == -1) return;

    if (_player.currentIndex == index && _currentPlaylist.length == 1) {
      await clearQueue();
      return;
    }
    await removeFromQueue(index);
  }

  Future<void> _moveInQueueUnlocked(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    if (oldIndex < 0 || oldIndex >= _currentPlaylist.length) return;
    if (newIndex < 0 || newIndex >= _currentPlaylist.length) return;

    await _player.moveAudioSource(oldIndex, newIndex);
    final song = _currentPlaylist.removeAt(oldIndex);
    _currentPlaylist.insert(newIndex, song);
    _queueController.add(List.unmodifiable(_currentPlaylist));
    _syncHandlerQueue();
    await savePlaylist();
  }

  @override
  Future<void> moveInQueue(int oldIndex, int newIndex) =>
      _runSerializedQueueOp(() => _moveInQueueUnlocked(oldIndex, newIndex));

  @override
  Future<void> clearQueue() => _runSerializedQueueOp(() async {
    await _player.stop();
    await _player.setAudioSources(const []);
    _currentPlaylist.clear();
    _queueController.add(const []);
    _syncHandlerQueue();
    await savePlaylist();
  });

  // ==================== INIT & LOAD METHODS ====================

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
      onSkipToPrevious: seekToPrevious,
      onToggleFavorite: (songId) => _songRepository.toggleFavorite(songId),
      isFavorite: _songRepository.isFavorite,
      onSetLoopMode: setLoopMode,
      onSetShuffleMode: setShuffleModeEnabled,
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
  Future<void> init() => _initFuture ??= _doInit().catchError((Object e) {
    _initFuture = null;
    if (kDebugMode) {
      debugPrint('JustAudioPlayer.init error: $e');
    }
  });

  Future<void> _doInit() async {
    await _ensureAudioService();

    await _recentTrackSub?.cancel();
    await _playingCountSub?.cancel();
    await _positionPersistSub?.cancel();
    await _favoritesSub?.cancel();
    await _processingStateSub?.cancel();

    _recentTrackSub = _player.currentIndexStream.listen((_) {
      _recordCurrentTrackIfPlaying();
      _updatePlayCount(_player.position);
    });
    _playingCountSub = _player.playingStream.listen((_) {
      _recordCurrentTrackIfPlaying();
      _updatePlayCount(_player.position);
    });
    _processingStateSub = _player.processingStateStream.listen((state) {
      if (state == ProcessingState.completed &&
          _player.loopMode == LoopMode.off) {
        unawaited(_player.pause());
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

    if (_storage.getValue<bool>(HiveBox.skipSilenceKey, defaultValue: false)) {
      await _storage.setValue(HiveBox.skipSilenceKey, false);
      try {
        await _player.setSkipSilenceEnabled(false);
      } catch (_) {}
    }

    _positionPersistSub = _player.positionStream.listen((pos) {
      _updatePlayCount(pos);
      if (!_player.playing) return;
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

      final playableSongs = savedPlaylist
          .where((s) => s.uri != null && s.uri!.isNotEmpty)
          .toList();
      final sources = _convertToAudioSources(playableSongs);
      if (sources.isEmpty) return;

      int initialIndex = 0;
      final savedTrackId = _storage.getNullable<String>(
        HiveBox.lastPlayedTrackIdKey,
      );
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
      final matchedSong = playableSongs[initialIndex];
      final trackIdMatches =
          savedTrackId == null ||
          savedTrackId.isEmpty ||
          matchedSong.id.toString() == savedTrackId;
      final rawSavedPosMs = trackIdMatches
          ? _storage.getValue<int>(
              HiveBox.lastPlayedPositionMsKey,
              defaultValue: 0,
            )
          : 0;
      final maxMs = (matchedSong.duration != null && matchedSong.duration! > 0)
          ? matchedSong.duration!
          : 86400000;
      final savedPos = Duration(milliseconds: rawSavedPosMs.clamp(0, maxMs));

      _currentPlaylist = playableSongs;
      _restoredIndex = initialIndex;
      _restoredPosition = savedPos;
      _queueController.add(List.unmodifiable(_currentPlaylist));

      await _player.setAudioSources(
        sources,
        initialIndex: initialIndex,
        initialPosition: savedPos,
        preload: true,
      );
      _restoredIndex = null;
      _restoredPosition = null;
      if (_hasUserLoaded) return;
      _syncHandlerQueue(currentIndex: initialIndex);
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

  Future<void> _configureAudioSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _becomingNoisySub = session.becomingNoisyEventStream.listen((_) {
        _resumeAfterInterruption = false;
        unawaited(pause());
      });
      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin) {
          if (event.type == AudioInterruptionType.duck) {
            _isDucked = true;
            unawaited(_player.setVolume(_effectiveVolume));
          } else if (event.type == AudioInterruptionType.pause) {
            _resumeAfterInterruption = _player.playing;
            unawaited(_player.pause());
          } else {
            _resumeAfterInterruption = false;
            unawaited(_player.pause());
          }
        } else {
          if (event.type == AudioInterruptionType.duck) {
            _isDucked = false;
            unawaited(_player.setVolume(_effectiveVolume));
          } else if (event.type == AudioInterruptionType.pause &&
              _resumeAfterInterruption) {
            _resumeAfterInterruption = false;
            unawaited(play());
          }
        }
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AudioSession configure skipped: $e');
      }
    }
  }

  Future<void> _restoreEqualizerSettings() =>
      _equalizerController.restoreSettings();

  void _recordCurrentTrackIfPlaying() {
    if (_isLoadingSequence || !_player.playing) return;
    final index = _player.currentIndex;
    if (index != null &&
        _currentPlaylist.isNotEmpty &&
        index >= 0 &&
        index < _currentPlaylist.length) {
      final songId = _currentPlaylist[index].id.toString();
      if (songId == _lastRecentSongId) return;
      _lastRecentSongId = songId;
      unawaited(_songRepository.addToRecentlyPlayed(songId));
    }
  }

  void _updatePlayCount(Duration position) {
    if (_isLoadingSequence) return;
    final index = _player.currentIndex;
    if (index == null ||
        _currentPlaylist.isEmpty ||
        index < 0 ||
        index >= _currentPlaylist.length) {
      return;
    }
    final song = _currentPlaylist[index];
    final songId = song.id.toString();
    final trackDuration =
        _player.duration ??
        (song.duration != null && song.duration! > 0
            ? Duration(milliseconds: song.duration!)
            : null);
    final shouldCount = _playCountTracker.update(
      songId: songId,
      isPlaying: _player.playing,
      position: position,
      trackDuration: trackDuration,
    );
    if (shouldCount) {
      unawaited(_songRepository.incrementPlayCount(songId));
    }
  }

  @override
  Future<void> load(
    MediaItem mediaItem,
    List<SongModel> playlist, {
    bool play = true,
  }) => _runSerializedQueueOp(() async {
    _hasUserLoaded = true;
    _restoredIndex = null;
    _restoredPosition = null;
    await _ensureAudioService();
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

      // Commit observable queue state ONLY after ExoPlayer confirms success.
      _currentPlaylist = validSongs;
      _queueController.add(List.unmodifiable(_currentPlaylist));
      _playCountTracker.reset();
      if (play) {
        _lastRecentSongId = null;
      }

      _syncHandlerQueue(currentIndex: initialIndex >= 0 ? initialIndex : null);
      await savePlaylist();

      _isLoadingSequence = false;
      if (play && sources.isNotEmpty) {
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

  @override
  Future<void> savePlaylist() async {
    await _storage.setValue(
      HiveBox.lastPlayedPlaylistKey,
      _currentPlaylist.map((song) => song.getMap).toList(),
    );
  }

  @override
  Future<List<SongModel>> loadPlaylist() async {
    final playlist = _storage.getValue<List<dynamic>>(
      HiveBox.lastPlayedPlaylistKey,
      defaultValue: const <dynamic>[],
    );
    final songs = playlist
        .whereType<Map<dynamic, dynamic>>()
        .map(SongModel.new)
        .toList();
    if (!Platform.isAndroid) return songs;
    return songs
        .where((s) => s.data.isNotEmpty && File(s.data).existsSync())
        .toList();
  }

  // ==================== PLAYBACK CONTROL ====================

  Future<bool> _rampVolume(double from, double to) async {
    final epoch = ++_volumeRampEpoch;
    const steps = 5;
    const stepDelay = Duration(milliseconds: 24);
    for (var i = 1; i <= steps; i++) {
      if (epoch != _volumeRampEpoch) return false;
      final v = from + (to - from) * (i / steps);
      await _player.setVolume(v.clamp(0.0, 1.0));
      if (i < steps) await Future<void>.delayed(stepDelay);
    }
    return epoch == _volumeRampEpoch;
  }

  void _persistPlaybackPosition(Duration pos) {
    final idx = currentSongIndex;
    if (idx != null && idx >= 0 && idx < _currentPlaylist.length) {
      unawaited(
        _storage.setValue(
          HiveBox.lastPlayedTrackIdKey,
          _currentPlaylist[idx].id.toString(),
        ),
      );
    }
    unawaited(
      _storage.setValue(HiveBox.lastPlayedPositionMsKey, pos.inMilliseconds),
    );
  }

  void _persistCurrentSongSnapshot() {
    final idx = currentSongIndex;
    if (idx != null && idx >= 0 && idx < _currentPlaylist.length) {
      final songId = _currentPlaylist[idx].id.toString();
      unawaited(_songRepository.addToRecentlyPlayed(songId));
      unawaited(_storage.setValue(HiveBox.lastPlayedTrackIdKey, songId));
    }
  }

  @override
  Future<void> play() async {
    if (_currentPlaylist.isEmpty) return;
    _restoredIndex = null;
    _restoredPosition = null;
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    final targetVol = _effectiveVolume;
    try {
      await _player.setVolume(0.0);
      unawaited(_rampVolume(0.0, targetVol));
    } catch (_) {}
    unawaited(_player.play());
  }

  @override
  Future<void> pause() async {
    _resumeAfterInterruption = false;
    _persistCurrentSongSnapshot();
    await _storage.setValue(
      HiveBox.lastPlayedPositionMsKey,
      currentPosition.inMilliseconds,
    );
    var completed = true;
    try {
      completed = await _rampVolume(_effectiveVolume, 0.0);
    } catch (_) {}
    if (!completed) return;
    await _player.pause();
    _volumeRampEpoch++;
    try {
      await _player.setVolume(_effectiveVolume);
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    _resumeAfterInterruption = false;
    _persistCurrentSongSnapshot();
    await _storage.setValue(
      HiveBox.lastPlayedPositionMsKey,
      currentPosition.inMilliseconds,
    );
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
    await _player.seekToPrevious();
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
    _targetVolume = volume.clamp(0.0, 1.0);
    return _player.setVolume(_targetVolume);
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
    return MediaItem(
      id: song.id.toString(),
      album: song.album,
      title: song.title,
      artist: song.artist,
      artUri: (Platform.isAndroid && song.albumId != null && song.albumId! > 0)
          ? Uri.parse('content://media/external/audio/albumart/${song.albumId}')
          : null,
      duration: Duration(milliseconds: song.duration ?? 0),
    );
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
  Future<void> dispose() async {
    _initFuture = null;
    await _recentTrackSub?.cancel();
    await _playingCountSub?.cancel();
    await _positionPersistSub?.cancel();
    await _becomingNoisySub?.cancel();
    await _interruptionSub?.cancel();
    await _favoritesSub?.cancel();
    await _processingStateSub?.cancel();
    await _audioHandler?.disposeHandler();
    await _queueController.close();
    await _player.dispose();
  }
}
