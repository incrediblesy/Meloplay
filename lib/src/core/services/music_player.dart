import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/audio_handler.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

abstract class MusicPlayer {
  Future<void> init();
  Future<void> load(MediaItem mediaItem, List<SongModel> playlist);
  MediaItem getMediaItemFromSong(SongModel song);
  Future<void> savePlaylist();
  Future<List<SongModel>> loadPlaylist();
  Future<void> setSequenceFromPlaylist(
    List<SongModel> playlist,
    SongModel lastPlayedSong,
  );
  Future<void> play();
  Future<void> pause();
  Future<void> stop();
  Future<void> seek(Duration position, {int? index});
  Future<void> seekToNext();
  Future<void> seekToPrevious();
  Stream<Duration> get position;
  Stream<Duration?> get duration;
  Stream<bool> get shuffleModeEnabled;
  Stream<LoopMode> get loopMode;
  Stream<bool> get playing;
  Stream<int?> get currentIndex;
  Stream<double> get speedStream;
  int? get currentSongIndex;
  MediaItem? get currentMediaItem;
  Duration get currentPosition;
  Duration get currentDuration;
  bool get isPlaying;
  bool get isShuffleEnabled;
  LoopMode get currentLoopMode;
  Stream<SequenceState?> get sequenceState;
  List<SongModel> get playlist;
  Stream<ProcessingState> get processingStateStream;
  Future<void> dispose();
  Future<void> setVolume(double volume);
  Future<void> setSpeed(double speed);
  Future<void> setShuffleModeEnabled(bool enabled);
  Future<void> setLoopMode(LoopMode loopMode);
  Future<void> setSkipSilenceEnabled(bool enabled);
  bool isSkipSilenceEnabled();

  // Queue/Playlist management
  Future<void> addToQueue(SongModel song);
  Future<void> addToQueueNext(SongModel song);
  Future<void> removeFromQueue(int index);
  Future<void> removeSongById(int songId);
  Future<void> moveInQueue(int oldIndex, int newIndex);
  Future<void> clearQueue();
  List<SongModel> get queue;
  Stream<List<SongModel>> get queueStream;
  int get queueSize;

  // Equalizer
  Future<bool> isEqualizerEnabled();
  Future<void> setEqualizerEnabled(bool enabled);
  Future<AndroidEqualizerParameters?> getEqualizerParameters();
  Future<void> setEqualizerBandLevel(int bandIndex, double gain);
  Future<void> resetEqualizer();
}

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
  }

  final AppStorage _storage;
  final SongRepository _songRepository;
  final AndroidEqualizer _equalizer;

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
  DateTime _lastPositionSaveTime = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastCountedAt = DateTime.fromMillisecondsSinceEpoch(0);
  String? _lastCountedSongId;
  bool _isLoadingSequence = false;
  bool _hasUserLoaded = false;
  int? _restoredIndex;
  Duration? _restoredPosition;
  int _volumeRampEpoch = 0;
  double _targetVolume = 1.0;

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
  Future<void> addToQueue(SongModel song) async {
    final existingIndex = _currentPlaylist.indexWhere((s) => s.id == song.id);

    if (existingIndex != -1) {
      await moveInQueue(existingIndex, _currentPlaylist.length - 1);
      return;
    }

    final newSource = _convertSingleToAudioSource(song);
    if (newSource == null) return;

    _currentPlaylist.add(song);
    _queueController.add(List.unmodifiable(_currentPlaylist));
    await _player.addAudioSource(newSource);
    _syncHandlerQueue();
    await savePlaylist();
  }

  @override
  Future<void> addToQueueNext(SongModel song) async {
    final currentIdx = _player.currentIndex;
    if (currentIdx == null) {
      await addToQueue(song);
      return;
    }

    final insertIndex = currentIdx + 1;
    final existingIndex = _currentPlaylist.indexWhere((s) => s.id == song.id);

    if (existingIndex != -1) {
      if (existingIndex == currentIdx) return;

      final targetIndex = existingIndex < insertIndex
          ? insertIndex - 1
          : insertIndex;
      await moveInQueue(existingIndex, targetIndex);
      return;
    }

    final newSource = _convertSingleToAudioSource(song);
    if (newSource == null) return;

    _currentPlaylist.insert(insertIndex, song);
    _queueController.add(List.unmodifiable(_currentPlaylist));
    await _player.insertAudioSource(insertIndex, newSource);
    _syncHandlerQueue();
    await savePlaylist();
  }

  @override
  Future<void> removeFromQueue(int index) async {
    if (index < 0 || index >= _currentPlaylist.length) return;

    _currentPlaylist.removeAt(index);
    _queueController.add(List.unmodifiable(_currentPlaylist));
    await _player.removeAudioSourceAt(index);
    _syncHandlerQueue();
    await savePlaylist();
  }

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

  @override
  Future<void> moveInQueue(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    if (oldIndex < 0 || oldIndex >= _currentPlaylist.length) return;
    if (newIndex < 0 || newIndex >= _currentPlaylist.length) return;

    final song = _currentPlaylist.removeAt(oldIndex);
    _currentPlaylist.insert(newIndex, song);
    _queueController.add(List.unmodifiable(_currentPlaylist));

    await _player.moveAudioSource(oldIndex, newIndex);
    _syncHandlerQueue();
    await savePlaylist();
  }

  @override
  Future<void> clearQueue() async {
    await _player.stop();
    _currentPlaylist.clear();
    _queueController.add(const []);
    await _player.setAudioSources([]);
    _syncHandlerQueue();
    await savePlaylist();
  }

  // ==================== INIT & LOAD METHODS ====================

  Future<void> _ensureAudioService() {
    return _audioServiceFuture ??= _initAudioService();
  }

  Future<void> _initAudioService() async {
    if (_audioHandler != null) return;
    final handler = MeloplayAudioHandler(
      _player,
      onToggleFavorite: (songId) => _songRepository.toggleFavorite(songId),
      isFavorite: _songRepository.isFavorite,
    );
    try {
      _audioHandler = await AudioService.init(
        builder: () => handler,
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.sy.meloplay.channel.audio',
          androidNotificationChannelName: 'Meloplay',
          androidNotificationIcon: 'drawable/ic_stat_meloplay',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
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

    _recentTrackSub = _player.currentIndexStream.listen(
      (_) => _recordCurrentTrackIfPlaying(),
    );
    _playingCountSub = _player.playingStream.listen(
      (_) => _recordCurrentTrackIfPlaying(),
    );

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
      if (!_player.playing) return;
      final now = DateTime.now();
      if (now.difference(_lastPositionSaveTime).inSeconds >= 5) {
        _lastPositionSaveTime = now;
        _storage.setValue(HiveBox.lastPlayedPositionMsKey, pos.inMilliseconds);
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
      final savedPosMs = _storage.getValue<int>(
        HiveBox.lastPlayedPositionMsKey,
        defaultValue: 0,
      );
      final savedPos = Duration(milliseconds: savedPosMs.clamp(0, 86400000));

      _currentPlaylist = playableSongs;
      _restoredIndex = initialIndex;
      _restoredPosition = savedPos;
      _queueController.add(List.unmodifiable(_currentPlaylist));

      await _player.setAudioSources(
        sources,
        initialIndex: initialIndex,
        initialPosition: savedPos,
        preload: false,
      );
      _syncHandlerQueue(currentIndex: initialIndex);
    } catch (e) {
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
        _player.pause();
      });
      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin) {
          if (event.type == AudioInterruptionType.duck) {
            _player.setVolume(0.3);
          } else {
            _player.pause();
          }
        } else {
          if (event.type == AudioInterruptionType.duck) {
            _player.setVolume(1.0);
          }
        }
      });
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AudioSession configure skipped: $e');
      }
    }
  }

  Future<void> _restoreEqualizerSettings() async {
    if (!Platform.isAndroid) return;
    try {
      final enabled = _storage.getValue<bool>(
        HiveBox.equalizerEnabledKey,
        defaultValue: false,
      );
      await _equalizer.setEnabled(enabled);

      final savedBands = _storage.getNullable<List<dynamic>>(
        HiveBox.equalizerBandsKey,
      );
      if (savedBands != null) {
        final params = await _equalizer.parameters.timeout(
          const Duration(milliseconds: 500),
        );
        for (var i = 0; i < params.bands.length && i < savedBands.length; i++) {
          final gain = (savedBands[i] as num).toDouble();
          await params.bands[i].setGain(gain);
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Equalizer restore skipped: $e');
      }
    }
  }

  void _recordCurrentTrackIfPlaying() {
    if (_isLoadingSequence || !_player.playing) return;
    final index = _player.currentIndex;
    if (index != null &&
        _currentPlaylist.isNotEmpty &&
        index >= 0 &&
        index < _currentPlaylist.length) {
      final songId = _currentPlaylist[index].id.toString();
      final now = DateTime.now();
      if (songId == _lastCountedSongId &&
          now.difference(_lastCountedAt).inSeconds < 3) {
        return;
      }
      if (songId == _lastCountedSongId) return;
      _lastCountedSongId = songId;
      _lastCountedAt = now;
      _songRepository.addToRecentlyPlayed(songId);
      _songRepository.incrementPlayCount(songId);
    }
  }

  @override
  Future<void> load(
    MediaItem mediaItem,
    List<SongModel> playlist, {
    bool play = true,
  }) async {
    _hasUserLoaded = true;
    _restoredIndex = null;
    _restoredPosition = null;
    await _ensureAudioService();
    _isLoadingSequence = true;
    try {
      final playableSongs = playlist
          .where((s) => s.uri != null && s.uri!.isNotEmpty)
          .toList();
      _currentPlaylist = playableSongs;
      _queueController.add(List.unmodifiable(_currentPlaylist));

      final sources = _convertToAudioSources(_currentPlaylist);
      final initialIndex = _currentPlaylist.indexWhere(
        (song) => song.id.toString() == mediaItem.id,
      );
      final safeIndex = initialIndex >= 0 ? initialIndex : 0;

      if (play) {
        _lastCountedSongId = null;
      }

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

      _syncHandlerQueue(currentIndex: initialIndex >= 0 ? initialIndex : null);
      await savePlaylist();

      _isLoadingSequence = false;
      if (play && sources.isNotEmpty) {
        await _player.play();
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
  }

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

  Future<void> _rampVolume(double from, double to) async {
    final epoch = ++_volumeRampEpoch;
    const steps = 5;
    const stepDelay = Duration(milliseconds: 24);
    for (var i = 1; i <= steps; i++) {
      if (epoch != _volumeRampEpoch) return;
      final v = from + (to - from) * (i / steps);
      await _player.setVolume(v.clamp(0.0, 1.0));
      if (i < steps) await Future<void>.delayed(stepDelay);
    }
  }

  void _persistCurrentSongSnapshot() {
    final idx = currentSongIndex;
    if (idx != null && idx >= 0 && idx < _currentPlaylist.length) {
      unawaited(
        _songRepository.addToRecentlyPlayed(
          _currentPlaylist[idx].id.toString(),
        ),
      );
    }
  }

  @override
  Future<void> play() async {
    if (_currentPlaylist.isEmpty) return;
    final pendingIndex = _restoredIndex;
    final pendingPos = _restoredPosition;
    if (pendingIndex != null &&
        pendingIndex >= 0 &&
        pendingIndex < _currentPlaylist.length) {
      // Keep _restoredIndex set during the initial prepare/seek so ExoPlayer's
      // transient index-0 emission on preload:false cannot flicker the UI.
      try {
        await _player.seek(pendingPos ?? Duration.zero, index: pendingIndex);
      } catch (_) {}
      _restoredIndex = null;
      _restoredPosition = null;
    }
    try {
      await _player.setVolume(0.0);
      unawaited(_rampVolume(0.0, _targetVolume));
    } catch (_) {}
    await _player.play();
  }

  @override
  Future<void> pause() async {
    _persistCurrentSongSnapshot();
    await _storage.setValue(
      HiveBox.lastPlayedPositionMsKey,
      currentPosition.inMilliseconds,
    );
    try {
      await _rampVolume(_targetVolume, 0.0);
    } catch (_) {}
    await _player.pause();
    _volumeRampEpoch++;
    try {
      await _player.setVolume(_targetVolume);
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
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
  Future<bool> isEqualizerEnabled() async {
    if (!Platform.isAndroid) return false;
    return _storage.getValue<bool>(
      HiveBox.equalizerEnabledKey,
      defaultValue: _equalizer.enabled,
    );
  }

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {
    await _storage.setValue(HiveBox.equalizerEnabledKey, enabled);
    if (Platform.isAndroid) {
      try {
        await _equalizer.setEnabled(enabled);
      } catch (_) {}
    }
  }

  @override
  Future<AndroidEqualizerParameters?> getEqualizerParameters() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _equalizer.parameters.timeout(
        const Duration(milliseconds: 800),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setEqualizerBandLevel(int bandIndex, double gain) async {
    if (!Platform.isAndroid) return;
    final stored = _storage.getNullable<List<dynamic>>(
      HiveBox.equalizerBandsKey,
    );
    final levels = stored != null
        ? stored.map((e) => (e as num).toDouble()).toList()
        : List<double>.filled(5, 0.0);
    while (levels.length <= bandIndex) {
      levels.add(0.0);
    }
    levels[bandIndex] = gain;
    await _storage.setValue(HiveBox.equalizerBandsKey, levels);

    try {
      final params = await _equalizer.parameters.timeout(
        const Duration(milliseconds: 500),
      );
      if (bandIndex >= 0 && bandIndex < params.bands.length) {
        await params.bands[bandIndex].setGain(gain);
      }
    } catch (_) {}
  }

  @override
  Future<void> resetEqualizer() async {
    if (!Platform.isAndroid) return;
    await _storage.setValue(
      HiveBox.equalizerBandsKey,
      List<double>.filled(5, 0.0),
    );
    try {
      final params = await _equalizer.parameters.timeout(
        const Duration(milliseconds: 500),
      );
      for (final band in params.bands) {
        await band.setGain(0.0);
      }
    } catch (_) {}
  }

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
    await _audioHandler?.disposeHandler();
    await _queueController.close();
    await _player.dispose();
  }
}
