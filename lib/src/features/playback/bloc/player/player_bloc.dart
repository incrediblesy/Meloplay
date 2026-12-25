import 'dart:async';

import 'package:meloplay/src/features/playback/bloc/player/player_queue_commands.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:meloplay/src/features/playback/engine/playback_constants.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';

export 'player_queue_commands.dart' show QueueBatchResult;

part 'player_event.dart';
part 'player_state.dart';

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  final MusicPlayer _player;
  Timer? _sleepTimer;
  bool _isReorderingQueue = false;
  int _loadEpoch = 0;
  int _pendingUserIndexChanges = 0;
  Timer? _userNavClearTimer;
  Future<void>? _subscribeFuture;
  late final _queueCommands = PlayerQueueCommands(
    _player,
    operations: _player is JustAudioPlayer ? _player.queueOperations : null,
  );

  StreamSubscription<dynamic>? _positionSub;
  StreamSubscription<dynamic>? _indexSub;
  StreamSubscription<dynamic>? _playingSub;
  StreamSubscription<dynamic>? _durationSub;
  StreamSubscription<dynamic>? _shuffleSub;
  StreamSubscription<dynamic>? _loopSub;
  StreamSubscription<dynamic>? _queueSub;
  StreamSubscription<dynamic>? _speedSub;
  StreamSubscription<ProcessingState>? _processingStateSub;

  Future<void> clearQueueConfirmed() async {
    _loadEpoch++;
    await _queueCommands.clear();
  }

  Future<QueueBatchResult> enqueueSongs(
    List<SongModel> songs, {
    required bool next,
  }) => _queueCommands.enqueueSongs(songs, next: next);

  Future<void> removeQueueOccurrence(int index) =>
      _queueCommands.removeQueueOccurrence(index);

  Future<void> restoreQueueOccurrence({
    required SongModel song,
    required int originalIndex,
    required List<SongModel> expectedQueue,
  }) => _queueCommands.restoreQueueOccurrence(
    song: song,
    originalIndex: originalIndex,
    expectedQueue: expectedQueue,
  );

  void _scheduleUserIndexChangeClear() {
    _userNavClearTimer?.cancel();
    _userNavClearTimer = Timer(const Duration(milliseconds: 500), () {
      if (_pendingUserIndexChanges > 0) _pendingUserIndexChanges--;
    });
  }

  void _markUserIndexChange() {
    _pendingUserIndexChanges++;
    _scheduleUserIndexChangeClear();
  }

  PlayerBloc(this._player) : super(const PlayerState()) {
    on<PlayerInit>(_onInit);
    on<PlayerSyncState>(_onSyncState);
    on<PlayerLoadPlaylist>(_onLoadPlaylist);
    on<PlayerPlay>((e, emit) => _player.play());
    on<PlayerPause>((e, emit) => _player.pause());
    on<PlayerSeek>(_onSeek);
    on<PlayerNext>((e, emit) async {
      _markUserIndexChange();
      await _player.seekToNext();
    });
    on<PlayerPrevious>(_onPrevious);
    on<PlayerSetShuffle>(_onSetShuffle);
    on<PlayerSetLoopMode>(_onSetLoopMode);
    on<PlayerSetSpeed>(_onSetSpeed);
    on<PlayerPositionChanged>(_onPositionChanged);
    on<PlayerIndexChanged>(_onIndexChanged);
    on<PlayerPlayingChanged>(
      (e, emit) => emit(state.copyWith(isPlaying: e.playing)),
    );
    on<PlayerProcessingStateChanged>(_onProcessingStateChanged);
    on<PlayerDurationChanged>(
      (e, emit) => emit(state.copyWith(duration: e.duration)),
    );
    on<PlayerShuffleChanged>(
      (e, emit) => emit(state.copyWith(isShuffleEnabled: e.enabled)),
    );
    on<PlayerLoopModeChanged>(
      (e, emit) => emit(state.copyWith(loopMode: e.loopMode)),
    );
    on<PlayerQueueChanged>(_onQueueChanged);
    on<PlayerSpeedChanged>((e, emit) => emit(state.copyWith(speed: e.speed)));
    on<PlayerAddToQueue>((e, emit) async {
      try {
        await _queueCommands.addToQueue(e.song);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'queueUpdateFailed');
      }
    });
    on<PlayerAddToQueueNext>((e, emit) async {
      try {
        await _queueCommands.addToQueueNext(e.song);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'queueUpdateFailed');
      }
    });
    on<PlayerRemoveFromQueue>((e, emit) async {
      try {
        await _queueCommands.removeFromQueue(e.index);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'queueUpdateFailed');
      }
    });
    on<PlayerRemoveSongById>((e, emit) async {
      try {
        await _queueCommands.removeSongById(e.songId);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'queueUpdateFailed');
      }
    });
    on<PlayerMoveInQueue>((e, emit) async {
      final list = List<SongModel>.from(state.playlist);
      if (e.oldIndex >= 0 &&
          e.oldIndex < list.length &&
          e.newIndex >= 0 &&
          e.newIndex < list.length &&
          e.oldIndex != e.newIndex) {
        final moved = list.removeAt(e.oldIndex);
        list.insert(e.newIndex, moved);
        var nextIndex = state.currentIndex;
        if (nextIndex == e.oldIndex) {
          nextIndex = e.newIndex;
        } else if (e.oldIndex < nextIndex && e.newIndex >= nextIndex) {
          nextIndex -= 1;
        } else if (e.oldIndex > nextIndex && e.newIndex <= nextIndex) {
          nextIndex += 1;
        }
        emit(state.copyWith(playlist: list, currentIndex: nextIndex));
      }
      _isReorderingQueue = true;
      try {
        await _queueCommands.moveInQueue(e.oldIndex, e.newIndex);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'queueReorderFailed');
      } finally {
        _isReorderingQueue = false;
      }
    });
    on<PlayerClearQueue>((e, emit) async {
      _loadEpoch++;
      try {
        await _queueCommands.clear();
        emit(
          state.copyWith(
            playlist: const [],
            clearCurrentSong: true,
            currentIndex: 0,
            isPlaying: false,
            position: Duration.zero,
            duration: Duration.zero,
            isLoading: false,
            clearError: true,
          ),
        );
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'queueClearFailed');
      }
    });
    on<PlayerSetSkipSilence>(_onSetSkipSilence);
    on<StartSleepTimer>(_onStartSleepTimer);
    on<StartSleepTimerEndOfTrack>(_onStartSleepTimerEndOfTrack);
    on<CancelSleepTimer>(_onCancelSleepTimer);
    on<UpdateSleepTimer>(_onUpdateSleepTimer);
  }

  Future<void> _subscribeToPlayerStreams() {
    final existing = _subscribeFuture;
    if (existing != null) return existing;
    final future = _doSubscribeToPlayerStreams();
    late final Future<void> tracked;
    tracked = future.whenComplete(() {
      if (identical(_subscribeFuture, tracked)) _subscribeFuture = null;
    });
    _subscribeFuture = tracked;
    return tracked;
  }

  Future<void> _doSubscribeToPlayerStreams() async {
    await _cancelSubscriptions();

    _positionSub = _player.position.listen(
      (pos) => add(PlayerPositionChanged(pos)),
    );

    _indexSub = _player.currentIndex.listen((i) => add(PlayerIndexChanged(i)));

    _playingSub = _player.playing.listen((p) => add(PlayerPlayingChanged(p)));

    _durationSub = _player.duration.listen((d) {
      if (d != null) {
        add(PlayerDurationChanged(d));
      }
    });

    _shuffleSub = _player.shuffleModeEnabled.listen(
      (enabled) => add(PlayerShuffleChanged(enabled)),
    );

    _loopSub = _player.loopMode.listen(
      (mode) => add(PlayerLoopModeChanged(mode)),
    );

    _queueSub = _player.queueStream.listen(
      (queue) => add(PlayerQueueChanged(queue)),
    );

    _speedSub = _player.speedStream.listen(
      (speed) => add(PlayerSpeedChanged(speed)),
    );

    _processingStateSub = _player.processingStateStream.listen(
      (processingState) => add(PlayerProcessingStateChanged(processingState)),
    );
  }

  Future<void> _ensureSubscribed() async {
    if (_positionSub == null) {
      await _subscribeToPlayerStreams();
    }
  }

  void _emitHydratedSnapshot(
    Emitter<PlayerState> emit, {
    required bool preserveExistingSong,
  }) {
    final initialQueue = _player.queue;
    final skipSilence = _player.isSkipSilenceEnabled();
    final isPlaying = _player.isPlaying;
    final position = _player.currentPosition;
    final duration = _player.currentDuration;
    final isShuffle = _player.isShuffleEnabled;
    final loopMode = _player.currentLoopMode;

    if (preserveExistingSong && state.currentSong != null) {
      emit(
        state.copyWith(
          isPlaying: isPlaying,
          position: position,
          duration: duration > Duration.zero ? duration : state.duration,
          isShuffleEnabled: isShuffle,
          loopMode: loopMode,
          skipSilence: skipSilence,
        ),
      );
      return;
    }

    if (initialQueue.isNotEmpty) {
      final rawIdx = _player.currentSongIndex ?? 0;
      final safeIdx = rawIdx.clamp(0, initialQueue.length - 1);
      final song = initialQueue[safeIdx];
      final resolvedDuration = duration > Duration.zero
          ? duration
          : Duration(milliseconds: song.duration ?? 0);
      emit(
        state.copyWith(
          playlist: initialQueue,
          currentIndex: safeIdx,
          currentSong: _player.getMediaItemFromSong(song),
          isPlaying: isPlaying,
          position: position,
          duration: resolvedDuration,
          isShuffleEnabled: isShuffle,
          loopMode: loopMode,
          skipSilence: skipSilence,
        ),
      );
    } else {
      emit(
        state.copyWith(
          isPlaying: isPlaying,
          isShuffleEnabled: isShuffle,
          loopMode: loopMode,
          skipSilence: skipSilence,
        ),
      );
    }
  }

  Future<void> _onInit(PlayerInit event, Emitter<PlayerState> emit) async {
    // Subscribe before init() so no stream event or error during init can leave
    // the UI disconnected from playback updates.
    await _subscribeToPlayerStreams();

    try {
      await _player.init();
    } catch (_) {
      // Keep stream subscriptions active even if restoring saved state fails.
    }

    _emitHydratedSnapshot(emit, preserveExistingSong: true);
  }

  Future<void> _onSyncState(
    PlayerSyncState event,
    Emitter<PlayerState> emit,
  ) async {
    await _ensureSubscribed();
    _emitHydratedSnapshot(emit, preserveExistingSong: false);
  }

  void _resyncQueueFromPlayer(
    Emitter<PlayerState> emit, {
    String? errorMessage,
  }) {
    final authoritativeQueue = _player.queue;
    if (authoritativeQueue.isEmpty) {
      emit(
        state.copyWith(
          playlist: const [],
          clearCurrentSong: true,
          currentIndex: 0,
          isPlaying: _player.isPlaying,
          position: Duration.zero,
          duration: Duration.zero,
          errorMessage: errorMessage,
        ),
      );
      return;
    }

    final rawIdx = _player.currentSongIndex ?? state.currentIndex;
    final safeIdx = rawIdx.clamp(0, authoritativeQueue.length - 1);
    final resolvedSong = authoritativeQueue[safeIdx];
    emit(
      state.copyWith(
        playlist: authoritativeQueue,
        currentIndex: safeIdx,
        currentSong: _player.getMediaItemFromSong(resolvedSong),
        errorMessage: errorMessage,
      ),
    );
  }

  Future<void> _onLoadPlaylist(
    PlayerLoadPlaylist event,
    Emitter<PlayerState> emit,
  ) async {
    final epoch = ++_loadEpoch;
    await _ensureSubscribed();
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      await _player.load(event.mediaItem, event.playlist);
      if (epoch != _loadEpoch) return;

      final activePlaylist = _player.queue;
      if (activePlaylist.isEmpty) {
        emit(
          state.copyWith(
            playlist: const [],
            clearCurrentSong: true,
            currentIndex: 0,
            isPlaying: _player.isPlaying,
            position: Duration.zero,
            duration: Duration.zero,
            isLoading: false,
            clearError: true,
          ),
        );
        return;
      }
      final idx = activePlaylist.indexWhere(
        (s) => s.id.toString() == event.mediaItem.id,
      );
      final safeIdx = idx >= 0 ? idx : 0;
      final actualSong = activePlaylist[safeIdx];
      final resolvedDuration = _player.currentDuration > Duration.zero
          ? _player.currentDuration
          : (actualSong.duration ?? 0) > 0
          ? Duration(milliseconds: actualSong.duration!)
          : (event.mediaItem.duration ?? Duration.zero);
      emit(
        state.copyWith(
          playlist: activePlaylist,
          currentSong: _player.getMediaItemFromSong(actualSong),
          currentIndex: safeIdx,
          isPlaying: _player.isPlaying,
          position: Duration.zero,
          duration: resolvedDuration,
          isLoading: false,
          clearError: true,
        ),
      );
    } catch (_) {
      if (epoch != _loadEpoch) return;
      emit(
        state.copyWith(isLoading: false, errorMessage: 'playbackTrackFailed'),
      );
    }
  }

  Future<void> _onPrevious(
    PlayerPrevious event,
    Emitter<PlayerState> emit,
  ) async {
    final pos = _player.currentPosition > Duration.zero
        ? _player.currentPosition
        : state.position;
    if (!event.forceSkip && pos > PlaybackConstants.previousRestartThreshold) {
      await _player.seek(Duration.zero);
      emit(state.copyWith(position: Duration.zero));
    } else {
      _markUserIndexChange();
      await _player.seekToPrevious();
    }
  }

  Future<void> _onSeek(PlayerSeek event, Emitter<PlayerState> emit) async {
    if (event.index != null) _markUserIndexChange();
    await _player.seek(event.position, index: event.index);
  }

  Future<void> _onSetShuffle(
    PlayerSetShuffle event,
    Emitter<PlayerState> emit,
  ) async {
    await _player.setShuffleModeEnabled(event.enabled);
  }

  Future<void> _onSetLoopMode(
    PlayerSetLoopMode event,
    Emitter<PlayerState> emit,
  ) async {
    await _player.setLoopMode(event.loopMode);
  }

  Future<void> _onSetSpeed(
    PlayerSetSpeed event,
    Emitter<PlayerState> emit,
  ) async {
    await _player.setSpeed(event.speed);
    emit(state.copyWith(speed: event.speed));
  }

  Future<void> _onSetSkipSilence(
    PlayerSetSkipSilence event,
    Emitter<PlayerState> emit,
  ) async {
    try {
      await _player.setSkipSilenceEnabled(event.enabled);
      emit(state.copyWith(skipSilence: event.enabled, clearError: true));
    } catch (_) {
      emit(state.copyWith(errorMessage: 'skipSilenceUnsupported'));
    }
  }

  void _onPositionChanged(
    PlayerPositionChanged event,
    Emitter<PlayerState> emit,
  ) {
    // Detect LoopMode.one / 1-song repeat wrap-around for End-of-Track sleep timer.
    final wrappedBack =
        state.position >= PlaybackConstants.previousRestartThreshold &&
        event.position < PlaybackConstants.replayPositionThreshold;
    final nearTrackEnd =
        state.duration > Duration.zero &&
        state.position >= state.duration - const Duration(milliseconds: 1500);
    final wrappedForSleep =
        state.sleepAtEndOfTrack &&
        state.isPlaying &&
        wrappedBack &&
        state.loopMode != LoopMode.off &&
        (state.loopMode == LoopMode.one || nearTrackEnd);

    if (wrappedForSleep) {
      unawaited(_player.stop());
      emit(
        state.copyWith(
          position: event.position,
          isSleepTimerActive: false,
          sleepAtEndOfTrack: false,
          clearSleepTimerRemaining: true,
        ),
      );
      return;
    }

    emit(state.copyWith(position: event.position));
  }

  void _onProcessingStateChanged(
    PlayerProcessingStateChanged event,
    Emitter<PlayerState> emit,
  ) {
    if (event.processingState != ProcessingState.completed) return;

    final shouldStopForSleep = state.sleepAtEndOfTrack;
    if (shouldStopForSleep) {
      unawaited(_player.stop());
    }

    if (shouldStopForSleep || state.loopMode == LoopMode.off) {
      emit(
        state.copyWith(
          isPlaying: state.loopMode == LoopMode.off ? false : null,
          isSleepTimerActive: shouldStopForSleep ? false : null,
          sleepAtEndOfTrack: shouldStopForSleep ? false : null,
          clearSleepTimerRemaining: shouldStopForSleep,
        ),
      );
    }
  }

  void _onQueueChanged(PlayerQueueChanged event, Emitter<PlayerState> emit) {
    if (event.queue.isEmpty) {
      emit(
        state.copyWith(
          playlist: const [],
          clearCurrentSong: true,
          currentIndex: 0,
          isPlaying: false,
          position: Duration.zero,
          duration: Duration.zero,
          isLoading: false,
        ),
      );
      return;
    }

    int resolvedIndex;
    final currentSongId = state.currentSong?.id;
    final playerIdx = _player.currentSongIndex;
    final byId = currentSongId != null
        ? event.queue.indexWhere((s) => s.id.toString() == currentSongId)
        : -1;
    final playerMatchesCurrent =
        playerIdx != null &&
        playerIdx >= 0 &&
        playerIdx < event.queue.length &&
        currentSongId != null &&
        event.queue[playerIdx].id.toString() == currentSongId;
    if (playerMatchesCurrent) {
      resolvedIndex = playerIdx;
    } else if (byId >= 0) {
      resolvedIndex = byId;
    } else if (playerIdx != null &&
        playerIdx >= 0 &&
        playerIdx < event.queue.length) {
      resolvedIndex = playerIdx;
    } else {
      resolvedIndex = state.currentIndex.clamp(0, event.queue.length - 1);
    }

    final resolvedSong = event.queue[resolvedIndex];
    final currentSong = state.currentSong?.id == resolvedSong.id.toString()
        ? state.currentSong
        : _player.getMediaItemFromSong(resolvedSong);

    emit(
      state.copyWith(
        playlist: event.queue,
        currentIndex: resolvedIndex,
        currentSong: currentSong,
      ),
    );
  }

  void _onIndexChanged(PlayerIndexChanged event, Emitter<PlayerState> emit) {
    if (_isReorderingQueue) return;
    final index = event.index;
    if (index == null || index < 0 || index >= state.playlist.length) return;

    // Cross-check against the player's authoritative MediaItem (when available)
    // so transient/stale index emissions during pause or shuffle never jump to
    // a random song in the bottom bar or player page.
    final authoritativeItem = _player.currentMediaItem;
    var resolvedIndex = index;
    var resolvedSong = state.playlist[index];
    if (authoritativeItem != null &&
        authoritativeItem.id != resolvedSong.id.toString()) {
      final matchingIdx = state.playlist.indexWhere(
        (s) => s.id.toString() == authoritativeItem.id,
      );
      if (matchingIdx >= 0) {
        resolvedIndex = matchingIdx;
        resolvedSong = state.playlist[matchingIdx];
      } else {
        return;
      }
    }

    if (state.currentIndex == resolvedIndex &&
        state.currentSong?.id == resolvedSong.id.toString()) {
      return;
    }

    final shouldStopForSleep =
        state.sleepAtEndOfTrack &&
        !(_pendingUserIndexChanges > 0 && _consumeUserIndexChange());
    if (shouldStopForSleep) {
      unawaited(_player.stop());
    }

    emit(
      state.copyWith(
        currentIndex: resolvedIndex,
        currentSong: _player.getMediaItemFromSong(resolvedSong),
        isSleepTimerActive: shouldStopForSleep ? false : null,
        sleepAtEndOfTrack: shouldStopForSleep ? false : null,
        clearSleepTimerRemaining: shouldStopForSleep,
      ),
    );
  }

  bool _consumeUserIndexChange() {
    if (_pendingUserIndexChanges <= 0) return false;
    _pendingUserIndexChanges--;
    return true;
  }

  // sleep timer events — single deadline timer (zero 1s background BLoC ticks;
  // visible countdown widgets derive remaining time from sleepTimerEndsAt).
  void _onStartSleepTimer(StartSleepTimer event, Emitter<PlayerState> emit) {
    _sleepTimer?.cancel();

    final endTime = DateTime.now().add(event.duration);

    emit(
      state.copyWith(
        sleepTimerRemaining: event.duration,
        sleepTimerEndsAt: endTime,
        isSleepTimerActive: true,
        sleepAtEndOfTrack: false,
      ),
    );

    _sleepTimer = Timer(event.duration, () {
      _sleepTimer = null;
      unawaited(_player.stop());
      if (!isClosed) {
        add(CancelSleepTimer());
      }
    });
  }

  void _onStartSleepTimerEndOfTrack(
    StartSleepTimerEndOfTrack event,
    Emitter<PlayerState> emit,
  ) {
    _sleepTimer?.cancel();
    _sleepTimer = null;

    emit(
      state.copyWith(
        clearSleepTimerRemaining: true,
        isSleepTimerActive: true,
        sleepAtEndOfTrack: true,
      ),
    );
  }

  void _onCancelSleepTimer(CancelSleepTimer event, Emitter<PlayerState> emit) {
    _sleepTimer?.cancel();
    _sleepTimer = null;

    emit(
      state.copyWith(
        clearSleepTimerRemaining: true,
        isSleepTimerActive: false,
        sleepAtEndOfTrack: false,
      ),
    );
  }

  void _onUpdateSleepTimer(UpdateSleepTimer event, Emitter<PlayerState> emit) {
    emit(
      state.copyWith(
        sleepTimerRemaining: event.remaining,
        isSleepTimerActive: true,
      ),
    );

    // Debug
  }

  Future<void> _cancelSubscriptions() async {
    await _positionSub?.cancel();
    await _indexSub?.cancel();
    await _playingSub?.cancel();
    await _durationSub?.cancel();
    await _shuffleSub?.cancel();
    await _loopSub?.cancel();
    await _queueSub?.cancel();
    await _speedSub?.cancel();
    await _processingStateSub?.cancel();
    _positionSub = null;
    _indexSub = null;
    _playingSub = null;
    _durationSub = null;
    _shuffleSub = null;
    _loopSub = null;
    _queueSub = null;
    _speedSub = null;
    _processingStateSub = null;
  }

  @override
  Future<void> close() async {
    final pendingSubscribe = _subscribeFuture;
    if (pendingSubscribe != null) {
      try {
        await pendingSubscribe;
      } catch (error, stack) {
        unawaited(
          ErrorLogger.instance.recordError(
            error,
            stack,
            context: 'PlayerBlocDisposeSubscribe',
          ),
        );
      }
    }
    await _cancelSubscriptions();
    _sleepTimer?.cancel();
    _userNavClearTimer?.cancel();
    return super.close();
  }
}
