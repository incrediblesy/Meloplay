import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:meloplay/src/features/playback/engine/playback_constants.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

part 'player_event.dart';
part 'player_state.dart';

class QueueBatchResult {
  const QueueBatchResult({required this.succeeded, required this.failed});

  final int succeeded;
  final int failed;
}

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  final MusicPlayer _player;
  Timer? _sleepTimer;
  bool _isReorderingQueue = false;
  int _loadEpoch = 0;
  Future<void> _confirmedQueueTail = Future<void>.value();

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
    await _serializeQueueMutation(_player.clearQueue);
  }

  Future<QueueBatchResult> enqueueSongs(
    List<SongModel> songs, {
    required bool next,
  }) => _serializeQueueMutation(() async {
    var succeeded = 0;
    var failed = 0;
    for (final song in next ? songs.reversed : songs) {
      try {
        if (next) {
          await _player.addToQueueNext(song);
        } else {
          await _player.addToQueue(song);
        }
        succeeded++;
      } catch (_) {
        failed++;
      }
    }
    return QueueBatchResult(succeeded: succeeded, failed: failed);
  });

  Future<void> removeQueueOccurrence(int index) =>
      _serializeQueueMutation(() => _player.removeFromQueue(index));

  Future<void> restoreQueueOccurrence({
    required SongModel song,
    required int originalIndex,
    required List<SongModel> expectedQueue,
  }) => _serializeQueueMutation(() async {
    final actual = _player.queue;
    if (!_sameQueue(actual, expectedQueue) ||
        actual.any((entry) => entry.id == song.id)) {
      throw StateError(
        'Queue changed; the removed occurrence cannot be restored safely.',
      );
    }
    await _player.addToQueue(song);
    final appendedIndex = _player.queue.length - 1;
    final destination = originalIndex.clamp(0, _player.queue.length - 1);
    if (appendedIndex != destination) {
      await _player.moveInQueue(appendedIndex, destination);
    }
  });

  Future<T> _serializeQueueMutation<T>(Future<T> Function() action) {
    final result = _confirmedQueueTail.then((_) => action());
    _confirmedQueueTail = result.then<void>((_) {}).catchError((Object _) {});
    return result;
  }

  bool _sameQueue(List<SongModel> first, List<SongModel> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      if (first[index].id != second[index].id) return false;
    }
    return true;
  }

  PlayerBloc(this._player) : super(const PlayerState()) {
    on<PlayerInit>(_onInit);
    on<PlayerSyncState>(_onSyncState);
    on<PlayerLoadPlaylist>(_onLoadPlaylist);
    on<PlayerPlay>((e, emit) => _player.play());
    on<PlayerPause>((e, emit) => _player.pause());
    on<PlayerSeek>(_onSeek);
    on<PlayerNext>((e, emit) => _player.seekToNext());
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
        await _player.addToQueue(e.song);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'Could not update queue');
      }
    });
    on<PlayerAddToQueueNext>((e, emit) async {
      try {
        await _player.addToQueueNext(e.song);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'Could not update queue');
      }
    });
    on<PlayerRemoveFromQueue>((e, emit) async {
      try {
        await _player.removeFromQueue(e.index);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'Could not update queue');
      }
    });
    on<PlayerRemoveSongById>((e, emit) async {
      try {
        await _player.removeSongById(e.songId);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'Could not update queue');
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
        await _player.moveInQueue(e.oldIndex, e.newIndex);
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'Could not reorder queue');
      } finally {
        _isReorderingQueue = false;
      }
    });
    on<PlayerClearQueue>((e, emit) async {
      _loadEpoch++;
      try {
        await _player.clearQueue();
        emit(
          state.copyWith(
            playlist: const [],
            clearCurrentSong: true,
            currentIndex: 0,
            isPlaying: false,
            position: Duration.zero,
            duration: Duration.zero,
            clearError: true,
          ),
        );
      } catch (_) {
        _resyncQueueFromPlayer(emit, errorMessage: 'Could not clear queue');
      }
    });
    on<PlayerSetSkipSilence>(_onSetSkipSilence);
    on<StartSleepTimer>(_onStartSleepTimer);
    on<StartSleepTimerEndOfTrack>(_onStartSleepTimerEndOfTrack);
    on<CancelSleepTimer>(_onCancelSleepTimer);
    on<UpdateSleepTimer>(_onUpdateSleepTimer);
  }

  Future<void> _subscribeToPlayerStreams() async {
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

      final activePlaylist = _player.queue.isNotEmpty
          ? _player.queue
          : event.playlist;
      final idx = activePlaylist.indexWhere(
        (s) => s.id.toString() == event.mediaItem.id,
      );
      final resolvedDuration = _player.currentDuration > Duration.zero
          ? _player.currentDuration
          : (event.mediaItem.duration ?? Duration.zero);
      emit(
        state.copyWith(
          playlist: activePlaylist,
          currentSong: event.mediaItem,
          currentIndex: idx >= 0 ? idx : 0,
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
        state.copyWith(
          isLoading: false,
          errorMessage: 'Could not play "${event.mediaItem.title}"',
        ),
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
      await _player.seekToPrevious();
    }
  }

  Future<void> _onSeek(PlayerSeek event, Emitter<PlayerState> emit) async {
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
      emit(
        state.copyWith(
          errorMessage: 'Skip silence is not supported on this device',
        ),
      );
    }
  }

  void _onPositionChanged(
    PlayerPositionChanged event,
    Emitter<PlayerState> emit,
  ) {
    // Detect LoopMode.one / 1-song repeat wrap-around for End-of-Track sleep timer.
    final wrappedForSleep =
        state.sleepAtEndOfTrack &&
        state.isPlaying &&
        state.position >= PlaybackConstants.previousRestartThreshold &&
        event.position < PlaybackConstants.replayPositionThreshold;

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
        ),
      );
      return;
    }

    int resolvedIndex;
    final currentSongId = state.currentSong?.id;
    final byId = currentSongId != null
        ? event.queue.indexWhere((s) => s.id.toString() == currentSongId)
        : -1;
    if (byId >= 0) {
      resolvedIndex = byId;
    } else {
      final playerIdx = _player.currentSongIndex;
      if (playerIdx != null &&
          playerIdx >= 0 &&
          playerIdx < event.queue.length) {
        resolvedIndex = playerIdx;
      } else {
        resolvedIndex = state.currentIndex.clamp(0, event.queue.length - 1);
      }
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

    final shouldStopForSleep = state.sleepAtEndOfTrack;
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
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    _sleepTimer?.cancel();
    return super.close();
  }
}
