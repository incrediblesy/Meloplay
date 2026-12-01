/// Shared playback behavior constants across UI controls, BLoC, and audio handler.
class PlaybackConstants {
  const PlaybackConstants._();

  /// If the current track has been playing longer than this threshold, tapping
  /// the Previous / Back button restarts the track from the beginning instead
  /// of skipping to the previous track.
  static const Duration previousRestartThreshold = Duration(seconds: 3);
}
