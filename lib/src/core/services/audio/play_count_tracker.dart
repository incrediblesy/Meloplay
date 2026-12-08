import 'package:meloplay/src/core/constants/playback_constants.dart';

/// Tracks active listening time per play instance so that:
/// - Rapidly skipping tracks does not inflate play counts.
/// - Pausing and resuming accumulates listening time without double-counting.
/// - Looping (`LoopMode.one`) or restarting a track counts each replay.
class PlayCountTracker {
  String? _activeSongId;
  bool _countedCurrentPlay = false;
  Duration _accumulatedPlayTime = Duration.zero;
  DateTime? _playingStartedAt;
  Duration? _lastPosition;

  /// Clears all tracking state (e.g., when loading a new queue to play).
  void reset() {
    _activeSongId = null;
    _countedCurrentPlay = false;
    _accumulatedPlayTime = Duration.zero;
    _playingStartedAt = null;
    _lastPosition = null;
  }

  /// Updates the tracker with the latest playback state and returns `true`
  /// when the current play instance crosses the listening threshold for the
  /// first time.
  bool update({
    required String songId,
    required bool isPlaying,
    required Duration position,
    Duration? trackDuration,
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();

    if (songId != _activeSongId) {
      _activeSongId = songId;
      _countedCurrentPlay = false;
      _accumulatedPlayTime = Duration.zero;
      _playingStartedAt = isPlaying ? timestamp : null;
      _lastPosition = position;
      return false;
    }

    // Detect loop-one / 1-song queue repeat / Previous-to-restart / completed-then-replay,
    // including when the seek back to start happens while paused or during a loop wrap.
    final isRestartJump =
        _lastPosition != null &&
        _lastPosition! >= PlaybackConstants.previousRestartThreshold &&
        position < PlaybackConstants.replayPositionThreshold;

    if (isRestartJump) {
      _countedCurrentPlay = false;
      _accumulatedPlayTime = Duration.zero;
      _playingStartedAt = isPlaying ? timestamp : null;
    }

    if (!isPlaying) {
      if (!isRestartJump) {
        _pauseAccumulation(timestamp);
      }
      _lastPosition = position;
      return false;
    }

    _playingStartedAt ??= timestamp;
    _lastPosition = position;

    if (_countedCurrentPlay) return false;

    final currentSegment = timestamp.difference(_playingStartedAt!);
    final elapsed =
        _accumulatedPlayTime +
        (currentSegment.isNegative ? Duration.zero : currentSegment);

    if (elapsed >= _requiredListenDuration(trackDuration)) {
      _countedCurrentPlay = true;
      return true;
    }

    return false;
  }

  void _pauseAccumulation(DateTime timestamp) {
    final startedAt = _playingStartedAt;
    if (startedAt == null) return;
    final segment = timestamp.difference(startedAt);
    if (!segment.isNegative) {
      _accumulatedPlayTime += segment;
    }
    _playingStartedAt = null;
  }

  Duration _requiredListenDuration(Duration? trackDuration) {
    const minDuration = PlaybackConstants.playCountMinListenDuration;
    if (trackDuration == null ||
        trackDuration <= Duration.zero ||
        trackDuration >= minDuration * 2) {
      return minDuration;
    }

    final halfMs = trackDuration.inMilliseconds ~/ 2;
    final clampedMs = halfMs.clamp(
      PlaybackConstants.playCountShortTrackMinDuration.inMilliseconds,
      minDuration.inMilliseconds,
    );
    return Duration(milliseconds: clampedMs);
  }
}
