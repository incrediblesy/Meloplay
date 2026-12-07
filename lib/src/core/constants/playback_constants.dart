/// Shared playback behavior constants across UI controls, BLoC, and audio handler.
class PlaybackConstants {
  const PlaybackConstants._();

  /// If the current track has been playing longer than this threshold, tapping
  /// the Previous / Back button restarts the track from the beginning instead
  /// of skipping to the previous track.
  static const Duration previousRestartThreshold = Duration(seconds: 3);

  /// Minimum active listening duration before a track playback counts toward
  /// play counts / Most Played.
  static const Duration playCountMinListenDuration = Duration(seconds: 10);

  /// Minimum active listening duration for very short tracks.
  static const Duration playCountShortTrackMinDuration = Duration(seconds: 1);

  /// Position below which a backward jump from >= [previousRestartThreshold]
  /// is treated as a track replay / loop-one restart.
  static const Duration replayPositionThreshold = Duration(seconds: 2);
}
