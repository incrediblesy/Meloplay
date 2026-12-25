import 'package:meloplay/src/features/playback/engine/playback_constants.dart';

final Stopwatch _defaultMonotonicStopwatch = Stopwatch()..start();

Duration _defaultMonotonicNow() => _defaultMonotonicStopwatch.elapsed;

/// Tracks active listening time per play instance so that:
/// - Rapidly skipping tracks does not inflate play counts.
/// - Pausing and resuming accumulates listening time without double-counting.
/// - Looping (`LoopMode.one`) or restarting a track counts each replay.
/// - Wall-clock jumps cannot inflate or erase elapsed listening time when
///   using the monotonic clock source.
class PlayCountTracker {
  PlayCountTracker({Duration Function()? monotonicNow})
    : _monotonicNow = monotonicNow ?? _defaultMonotonicNow;

  final Duration Function() _monotonicNow;

  String? _activeSongId;
  bool _countedCurrentPlay = false;
  Duration _accumulatedPlayTime = Duration.zero;
  Duration? _playingStartedElapsed;
  Duration? _lastPosition;
  Duration? _trackDuration;

  /// Clears all tracking state (e.g., when loading a new queue to play).
  void reset() {
    _activeSongId = null;
    _countedCurrentPlay = false;
    _accumulatedPlayTime = Duration.zero;
    _playingStartedElapsed = null;
    _lastPosition = null;
    _trackDuration = null;
  }

  /// Pauses active play-time accumulation without resetting the current track's
  /// accumulated progress (e.g. on pause or transient buffering). Returns
  /// `true` when pausing crosses the listening threshold for the first time.
  bool pause({DateTime? now}) {
    final elapsedNow = now != null
        ? Duration(milliseconds: now.millisecondsSinceEpoch)
        : _monotonicNow();
    _pauseAccumulation(elapsedNow);
    return _crossedThreshold();
  }

  bool finalize({DateTime? now}) {
    final elapsedNow = now != null
        ? Duration(milliseconds: now.millisecondsSinceEpoch)
        : _monotonicNow();
    _pauseAccumulation(elapsedNow);
    return _crossedThreshold();
  }

  bool _crossedThreshold() {
    if (_countedCurrentPlay) return false;
    if (_accumulatedPlayTime >= _requiredListenDuration(_trackDuration)) {
      _countedCurrentPlay = true;
      return true;
    }
    return false;
  }

  /// Updates the tracker with the latest playback state and returns `true`
  /// when the current play instance crosses the listening threshold for the
  /// first time.
  ///
  /// When [now] is provided (typically in unit tests), elapsed time is
  /// derived from [now]; otherwise the monotonic [_monotonicNow] source is
  /// used so wall-clock adjustments cannot affect play thresholds.
  bool update({
    required String songId,
    required bool isPlaying,
    required Duration position,
    Duration? trackDuration,
    DateTime? now,
  }) {
    final elapsedNow = now != null
        ? Duration(milliseconds: now.millisecondsSinceEpoch)
        : _monotonicNow();

    if (songId != _activeSongId) {
      _activeSongId = songId;
      _countedCurrentPlay = false;
      _accumulatedPlayTime = Duration.zero;
      _playingStartedElapsed = isPlaying ? elapsedNow : null;
      _lastPosition = position;
      _trackDuration = trackDuration;
      return false;
    }
    _trackDuration = trackDuration ?? _trackDuration;

    // Detect loop-one / 1-song queue repeat / Previous-to-restart / completed-then-replay,
    // including when the seek back to start happens while paused or during a loop wrap.
    final isRestartJump =
        _lastPosition != null &&
        _lastPosition! >= PlaybackConstants.previousRestartThreshold &&
        position < PlaybackConstants.replayPositionThreshold;

    if (isRestartJump) {
      _countedCurrentPlay = false;
      _accumulatedPlayTime = Duration.zero;
      _playingStartedElapsed = isPlaying ? elapsedNow : null;
    }

    if (!isPlaying) {
      if (!isRestartJump) {
        _pauseAccumulation(elapsedNow);
      }
      _lastPosition = position;
      return _crossedThreshold();
    }

    _playingStartedElapsed ??= elapsedNow;
    _lastPosition = position;

    if (_countedCurrentPlay) return false;

    final currentSegment = elapsedNow - _playingStartedElapsed!;
    final elapsed =
        _accumulatedPlayTime +
        (currentSegment.isNegative ? Duration.zero : currentSegment);

    if (elapsed >= _requiredListenDuration(_trackDuration)) {
      _countedCurrentPlay = true;
      return true;
    }

    return false;
  }

  void _pauseAccumulation(Duration elapsedNow) {
    final startedAt = _playingStartedElapsed;
    if (startedAt == null) return;
    final segment = elapsedNow - startedAt;
    if (!segment.isNegative) {
      _accumulatedPlayTime += segment;
    }
    _playingStartedElapsed = null;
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
