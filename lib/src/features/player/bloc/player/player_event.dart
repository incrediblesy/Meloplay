part of 'player_bloc.dart';

abstract class PlayerEvent extends Equatable {
  const PlayerEvent();

  @override
  List<Object?> get props => [];
}

class PlayerInit extends PlayerEvent {}

class PlayerSyncState extends PlayerEvent {
  const PlayerSyncState();
}

class PlayerLoadPlaylist extends PlayerEvent {
  final MediaItem mediaItem;
  final List<SongModel> playlist;

  const PlayerLoadPlaylist({required this.mediaItem, required this.playlist});

  @override
  List<Object?> get props => [mediaItem, playlist];
}

class PlayerPlay extends PlayerEvent {}

class PlayerPause extends PlayerEvent {}

class PlayerSeek extends PlayerEvent {
  final Duration position;
  final int? index;

  const PlayerSeek(this.position, {this.index});

  @override
  List<Object?> get props => [position, index];
}

class PlayerNext extends PlayerEvent {}

class PlayerPrevious extends PlayerEvent {
  /// When true (e.g. swipe/slide gesture), always skips to the previous track
  /// regardless of current playback position.
  final bool forceSkip;

  const PlayerPrevious({this.forceSkip = false});

  @override
  List<Object?> get props => [forceSkip];
}

class PlayerSetShuffle extends PlayerEvent {
  final bool enabled;

  const PlayerSetShuffle(this.enabled);

  @override
  List<Object?> get props => [enabled];
}

class PlayerSetLoopMode extends PlayerEvent {
  final LoopMode loopMode;

  const PlayerSetLoopMode(this.loopMode);

  @override
  List<Object?> get props => [loopMode];
}

class PlayerPositionChanged extends PlayerEvent {
  final Duration position;

  const PlayerPositionChanged(this.position);

  @override
  List<Object?> get props => [position];
}

class PlayerIndexChanged extends PlayerEvent {
  final int? index;

  const PlayerIndexChanged(this.index);

  @override
  List<Object?> get props => [index];
}

class PlayerPlayingChanged extends PlayerEvent {
  final bool playing;

  const PlayerPlayingChanged(this.playing);

  @override
  List<Object?> get props => [playing];
}

class PlayerDurationChanged extends PlayerEvent {
  final Duration duration;

  const PlayerDurationChanged(this.duration);

  @override
  List<Object?> get props => [duration];
}

class PlayerShuffleChanged extends PlayerEvent {
  final bool enabled;

  const PlayerShuffleChanged(this.enabled);

  @override
  List<Object?> get props => [enabled];
}

class PlayerLoopModeChanged extends PlayerEvent {
  final LoopMode loopMode;

  const PlayerLoopModeChanged(this.loopMode);

  @override
  List<Object?> get props => [loopMode];
}

class PlayerQueueChanged extends PlayerEvent {
  final List<SongModel> queue;

  const PlayerQueueChanged(this.queue);

  @override
  List<Object?> get props => [queue];
}

class PlayerSetSpeed extends PlayerEvent {
  final double speed;

  const PlayerSetSpeed(this.speed);

  @override
  List<Object?> get props => [speed];
}

class PlayerSpeedChanged extends PlayerEvent {
  final double speed;

  const PlayerSpeedChanged(this.speed);

  @override
  List<Object?> get props => [speed];
}

class PlayerProcessingStateChanged extends PlayerEvent {
  final ProcessingState processingState;

  const PlayerProcessingStateChanged(this.processingState);

  @override
  List<Object?> get props => [processingState];
}

class PlayerAddToQueue extends PlayerEvent {
  final SongModel song;

  const PlayerAddToQueue(this.song);

  @override
  List<Object?> get props => [song];
}

class PlayerAddToQueueNext extends PlayerEvent {
  final SongModel song;

  const PlayerAddToQueueNext(this.song);

  @override
  List<Object?> get props => [song];
}

class PlayerRemoveFromQueue extends PlayerEvent {
  final int index;

  const PlayerRemoveFromQueue(this.index);

  @override
  List<Object?> get props => [index];
}

class PlayerRemoveSongById extends PlayerEvent {
  final int songId;

  const PlayerRemoveSongById(this.songId);

  @override
  List<Object?> get props => [songId];
}

class PlayerMoveInQueue extends PlayerEvent {
  final int oldIndex;
  final int newIndex;

  const PlayerMoveInQueue({required this.oldIndex, required this.newIndex});

  @override
  List<Object?> get props => [oldIndex, newIndex];
}

class PlayerClearQueue extends PlayerEvent {
  const PlayerClearQueue();
}

class PlayerSetSkipSilence extends PlayerEvent {
  final bool enabled;

  const PlayerSetSkipSilence(this.enabled);

  @override
  List<Object?> get props => [enabled];
}

class PlayerRefreshSongs extends PlayerEvent {
  const PlayerRefreshSongs();
}

// Sleep timer events
class StartSleepTimer extends PlayerEvent {
  final Duration duration;
  const StartSleepTimer(this.duration);
}

class StartSleepTimerEndOfTrack extends PlayerEvent {
  const StartSleepTimerEndOfTrack();
}

class CancelSleepTimer extends PlayerEvent {}

class UpdateSleepTimer extends PlayerEvent {
  final Duration remaining;
  const UpdateSleepTimer(this.remaining);
}
