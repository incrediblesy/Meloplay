import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:audio_service/audio_service.dart';
import 'package:meloplay/src/core/services/music_player.dart';
import 'package:on_audio_query/on_audio_query.dart';

part 'player_event.dart';
part 'player_state.dart';

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  final MusicPlayer _player;
  Timer? _sleepTimer;
  bool _isReorderingQueue = false;

  StreamSubscription? _positionSub;
  StreamSubscription? _indexSub;
  StreamSubscription? _playingSub;
  StreamSubscription? _durationSub;
  StreamSubscription? _shuffleSub;
  StreamSubscription? _loopSub;
  StreamSubscription? _queueSub;
  StreamSubscription? _speedSub;

  PlayerBloc(this._player) : super(const PlayerState()) {
    on<PlayerInit>(_onInit);
    on<PlayerLoadPlaylist>(_onLoadPlaylist);
    on<PlayerPlay>((e, emit) => _player.play());
    on<PlayerPause>((e, emit) => _player.pause());
    on<PlayerSeek>(_onSeek);
    on<PlayerNext>((e, emit) => _player.seekToNext());
    on<PlayerPrevious>((e, emit) => _player.seekToPrevious());
    on<PlayerSetShuffle>(_onSetShuffle);
    on<PlayerSetLoopMode>(_onSetLoopMode);
    on<PlayerSetSpeed>(_onSetSpeed);
    on<PlayerPositionChanged>(
      (e, emit) => emit(state.copyWith(position: e.position)),
    );
    on<PlayerIndexChanged>(_onIndexChanged);
    on<PlayerPlayingChanged>(
      (e, emit) => emit(state.copyWith(isPlaying: e.playing)),
    );
    on<PlayerDurationChanged>(
      (e, emit) => emit(state.copyWith(duration: e.duration)),
    );
    on<PlayerShuffleChanged>(
      (e, emit) => emit(state.copyWith(isShuffleEnabled: e.enabled)),
    );
    on<PlayerLoopModeChanged>(
      (e, emit) => emit(state.copyWith(loopMode: e.loopMode)),
    );
    on<PlayerQueueChanged>((e, emit) {
      if (e.queue.isEmpty) {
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
      } else {
        emit(state.copyWith(playlist: e.queue));
      }
    });
    on<PlayerSpeedChanged>(
      (e, emit) => emit(state.copyWith(speed: e.speed)),
    );
    on<PlayerAddToQueue>((e, emit) => _player.addToQueue(e.song));
    on<PlayerAddToQueueNext>((e, emit) => _player.addToQueueNext(e.song));
    on<PlayerRemoveFromQueue>((e, emit) => _player.removeFromQueue(e.index));
    on<PlayerRemoveSongById>((e, emit) => _player.removeSongById(e.songId));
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
      } finally {
        _isReorderingQueue = false;
      }
    });
    on<PlayerClearQueue>((e, emit) async {
      await _player.clearQueue();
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
    });
    on<PlayerSetSkipSilence>(_onSetSkipSilence);
    on<StartSleepTimer>(_onStartSleepTimer);
    on<CancelSleepTimer>(_onCancelSleepTimer);
    on<UpdateSleepTimer>(_onUpdateSleepTimer);
  }

  Future<void> _onInit(PlayerInit event, Emitter<PlayerState> emit) async {
    await _player.init();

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

    final initialQueue = _player.queue;
    final skipSilence = _player.isSkipSilenceEnabled();
    if (initialQueue.isNotEmpty) {
      final rawIdx = _player.currentSongIndex ?? 0;
      final safeIdx = rawIdx.clamp(0, initialQueue.length - 1);
      final song = initialQueue[safeIdx];
      emit(
        state.copyWith(
          playlist: initialQueue,
          currentIndex: safeIdx,
          currentSong: _player.getMediaItemFromSong(song),
          skipSilence: skipSilence,
        ),
      );
    } else if (skipSilence) {
      emit(state.copyWith(skipSilence: skipSilence));
    }
  }

  Future<void> _onLoadPlaylist(
    PlayerLoadPlaylist event,
    Emitter<PlayerState> emit,
  ) async {
    emit(state.copyWith(isLoading: true, clearError: true));

    try {
      await _player.load(event.mediaItem, event.playlist);

      final idx = event.playlist.indexWhere(
        (s) => s.id.toString() == event.mediaItem.id,
      );
      emit(
        state.copyWith(
          playlist: event.playlist,
          currentSong: event.mediaItem,
          currentIndex: idx >= 0 ? idx : 0,
          isLoading: false,
          clearError: true,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isLoading: false,
          errorMessage: 'Could not play "${event.mediaItem.title}"',
        ),
      );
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

  void _onIndexChanged(PlayerIndexChanged event, Emitter<PlayerState> emit) {
    if (_isReorderingQueue) return;
    final index = event.index;
    if (index == null || index < 0 || index >= state.playlist.length) return;

    final song = state.playlist[index];
    if (state.currentIndex == index &&
        state.currentSong?.id == song.id.toString()) {
      return;
    }

    emit(
      state.copyWith(
        currentIndex: index,
        currentSong: _player.getMediaItemFromSong(song),
      ),
    );
  }

  // sleep timer events
  void _onStartSleepTimer(StartSleepTimer event, Emitter<PlayerState> emit) {
    // Cancel existing timer
    _sleepTimer?.cancel();

    final endTime = DateTime.now().add(event.duration);

    // Update state immediately
    emit(
      state.copyWith(
        sleepTimerRemaining: event.duration,
        isSleepTimerActive: true,
      ),
    );

    // Start periodic timer to update remaining time
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final remaining = endTime.difference(DateTime.now());

      if (remaining <= Duration.zero) {
        // Time's up - stop the music
        timer.cancel();
        _sleepTimer = null;
        _player.stop();

        // Update state to inactive
        add(CancelSleepTimer());
      } else {
        // Update remaining time
        add(UpdateSleepTimer(remaining));
      }
    });
  }

  void _onCancelSleepTimer(CancelSleepTimer event, Emitter<PlayerState> emit) {
    _sleepTimer?.cancel();
    _sleepTimer = null;

    emit(state.copyWith(sleepTimerRemaining: null, isSleepTimerActive: false));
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
  }

  @override
  Future<void> close() async {
    await _cancelSubscriptions();
    _sleepTimer?.cancel();
    return super.close();
  }
}
