import 'dart:async';

import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/services/audio/play_count_tracker.dart';

final Stopwatch _defaultAccountingStopwatch = Stopwatch()..start();

Duration _defaultAccountingMonotonicNow() =>
    _defaultAccountingStopwatch.elapsed;

/// Signature for persisting qualified plays and listening duration atomically.
typedef PersistPlaybackActivity = Future<void> Function({
  required String songId,
  required int addedSeconds,
  required int addedPlays,
  required DateTime now,
});

/// Coordinates [PlayCountTracker] and [ListeningStatsTracker] using a single
/// effective-playback predicate, monotonic elapsed time, stable playback
/// instance identity, previous-track flushing, and failure retry buffering.
class PlaybackAccountingCoordinator {
  PlaybackAccountingCoordinator({
    required PersistPlaybackActivity onPersist,
    void Function(Object error, StackTrace stackTrace)? onError,
    Duration Function()? monotonicNow,
    DateTime Function()? calendarNow,
  }) : _onPersist = onPersist,
       _onError = onError,
       _monotonicNow = monotonicNow ?? _defaultAccountingMonotonicNow,
       _calendarNow = calendarNow ?? DateTime.now,
       _playCountTracker = PlayCountTracker(
         monotonicNow: monotonicNow ?? _defaultAccountingMonotonicNow,
       ),
       _statsTracker = ListeningStatsTracker(
         monotonicNow: monotonicNow ?? _defaultAccountingMonotonicNow,
       );

  static const int _maxPendingSongs = 128;

  final PersistPlaybackActivity _onPersist;
  final void Function(Object error, StackTrace stackTrace)? _onError;
  final Duration Function() _monotonicNow;
  final DateTime Function() _calendarNow;
  final PlayCountTracker _playCountTracker;
  final ListeningStatsTracker _statsTracker;

  String? _currentSongId;
  String? _currentInstanceKey;
  bool _wasEffectivelyPlaying = false;

  final Map<String, int> _pendingSeconds = <String, int>{};
  final Map<String, int> _pendingPlays = <String, int>{};

  /// Returns `true` only when the engine has a valid active track, is playing,
  /// is in [ProcessingState.ready], and is not mid-sequence-load.
  static bool isEffectivelyPlaying({
    required String? songId,
    required bool isPlaying,
    required ProcessingState processingState,
    required bool isLoadingSequence,
  }) {
    return songId != null &&
        songId.isNotEmpty &&
        isPlaying &&
        processingState == ProcessingState.ready &&
        !isLoadingSequence;
  }

  /// Processes a playback state update, flushing any previous active segment
  /// before transitioning to a new playback instance or inactive state.
  ///
  /// Pass [playbackInstanceToken] (for example, the [IndexedAudioSource] object
  /// for the active queue entry) so queue reorders keep the same instance
  /// identity while duplicate occurrences of the same song remain distinct.
  void onPlaybackState({
    required String? songId,
    int? queueIndex,
    Object? playbackInstanceToken,
    required bool isPlaying,
    required ProcessingState processingState,
    required bool isLoadingSequence,
    required Duration position,
    Duration? trackDuration,
  }) {
    final monotonicTs = DateTime.fromMillisecondsSinceEpoch(
      _monotonicNow().inMilliseconds,
    );
    final hasValidSong = songId != null && songId.isNotEmpty;
    final nextInstanceKey = hasValidSong
        ? (playbackInstanceToken != null
              ? '${identityHashCode(playbackInstanceToken)}_$songId'
              : songId)
        : null;
    final nextEffective = isEffectivelyPlaying(
      songId: songId,
      isPlaying: isPlaying,
      processingState: processingState,
      isLoadingSequence: isLoadingSequence,
    );

    final trackChanged = nextInstanceKey != _currentInstanceKey;
    final isCompleted = processingState == ProcessingState.completed;
    final isIdleOrEmpty =
        !hasValidSong || processingState == ProcessingState.idle;
    final isTransientHold =
        isLoadingSequence ||
        processingState == ProcessingState.loading ||
        processingState == ProcessingState.buffering;

    // 1. Handle completion of the currently tracked item: flush final seconds,
    //    check whether completion crossed the play-count threshold, then reset
    //    the play-count cycle so replaying the same track counts again.
    if (isCompleted) {
      final activeSong = _currentSongId ?? (hasValidSong ? songId : null);
      final activeKey = _currentInstanceKey ?? nextInstanceKey;
      var flushedSeconds = 0;
      var countedPlay = false;
      if (activeSong != null && _wasEffectivelyPlaying) {
        if (activeKey != null) {
          countedPlay = _playCountTracker.update(
            songId: activeKey,
            isPlaying: true,
            position: position,
            trackDuration: trackDuration,
            now: monotonicTs,
          );
        }
        flushedSeconds = _statsTracker.recordTick(
          isPlaying: false,
          now: monotonicTs,
          flush: true,
        );
      } else {
        _statsTracker.reset();
      }
      _wasEffectivelyPlaying = false;
      _playCountTracker.reset();
      _currentSongId = null;
      _currentInstanceKey = null;

      if (activeSong != null && (flushedSeconds > 0 || countedPlay)) {
        _dispatchPersist(
          songId: activeSong,
          addedSeconds: flushedSeconds,
          addedPlays: countedPlay ? 1 : 0,
          now: _calendarNow(),
        );
      }
      return;
    }

    // 2. Handle idle / empty song state: flush previous active segment and clear.
    if (isIdleOrEmpty) {
      flush(resetPlayCount: true);
      return;
    }

    // 3. Handle track/instance change: flush previous track before switching.
    if (trackChanged && _currentSongId != null) {
      if (_wasEffectivelyPlaying) {
        final flushedPrev = _statsTracker.recordTick(
          isPlaying: false,
          now: monotonicTs,
          flush: true,
        );
        if (flushedPrev > 0) {
          _dispatchPersist(
            songId: _currentSongId!,
            addedSeconds: flushedPrev,
            addedPlays: 0,
            now: _calendarNow(),
          );
        }
      } else {
        _statsTracker.reset();
      }
      _wasEffectivelyPlaying = false;
      _playCountTracker.reset();
    }

    // 4. Handle transient loading/buffering/sequence-load without losing
    //    in-progress play-count accumulation for the same track.
    if (isTransientHold) {
      if (_wasEffectivelyPlaying && _currentSongId != null) {
        final flushedHold = _statsTracker.recordTick(
          isPlaying: false,
          now: monotonicTs,
          flush: true,
        );
        if (flushedHold > 0) {
          _dispatchPersist(
            songId: _currentSongId!,
            addedSeconds: flushedHold,
            addedPlays: 0,
            now: _calendarNow(),
          );
        }
      } else {
        _statsTracker.reset();
      }
      _wasEffectivelyPlaying = false;
      if (!trackChanged) {
        _playCountTracker.pause(now: monotonicTs);
      }
      if (!isLoadingSequence) {
        _currentSongId = songId;
        _currentInstanceKey = nextInstanceKey;
      }
      return;
    }

    // 5. Ready state: update both trackers under the single effective predicate.
    _currentSongId = songId;
    _currentInstanceKey = nextInstanceKey;

    final shouldCount = _playCountTracker.update(
      songId: nextInstanceKey!,
      isPlaying: nextEffective,
      position: position,
      trackDuration: trackDuration,
      now: monotonicTs,
    );
    final flushedSeconds = _statsTracker.recordTick(
      isPlaying: nextEffective,
      now: monotonicTs,
      flush: !nextEffective && _wasEffectivelyPlaying,
    );
    _wasEffectivelyPlaying = nextEffective;

    if (flushedSeconds > 0 || shouldCount) {
      _dispatchPersist(
        songId: songId,
        addedSeconds: flushedSeconds,
        addedPlays: shouldCount ? 1 : 0,
        now: _calendarNow(),
      );
    }
  }

  /// Flushes any pending whole listening seconds (e.g. before pause, stop,
  /// queue replacement/clear, or disposal).
  ///
  /// When [resetPlayCount] is `false` (pause), pauses play-count accumulation
  /// so paused wall-clock time is never counted upon resume.
  void flush({bool resetPlayCount = false}) {
    final monotonicTs = DateTime.fromMillisecondsSinceEpoch(
      _monotonicNow().inMilliseconds,
    );
    final songId = _currentSongId;
    if (songId != null && _wasEffectivelyPlaying) {
      final flushed = _statsTracker.recordTick(
        isPlaying: false,
        now: monotonicTs,
        flush: true,
      );
      if (flushed > 0) {
        _dispatchPersist(
          songId: songId,
          addedSeconds: flushed,
          addedPlays: 0,
          now: _calendarNow(),
        );
      }
    } else {
      _statsTracker.reset();
    }
    _wasEffectivelyPlaying = false;
    if (resetPlayCount) {
      _playCountTracker.reset();
      _currentSongId = null;
      _currentInstanceKey = null;
    } else {
      _playCountTracker.pause(now: monotonicTs);
    }
  }

  void _dispatchPersist({
    required String songId,
    required int addedSeconds,
    required int addedPlays,
    required DateTime now,
  }) {
    final retrySec = _pendingSeconds.remove(songId) ?? 0;
    final retryPlays = _pendingPlays.remove(songId) ?? 0;
    final totalSeconds = addedSeconds + retrySec;
    final totalPlays = addedPlays + retryPlays;
    if (totalSeconds <= 0 && totalPlays <= 0) return;

    unawaited(
      _onPersist(
        songId: songId,
        addedSeconds: totalSeconds,
        addedPlays: totalPlays,
        now: now,
      ).catchError((Object e, StackTrace st) {
        _requeueFailedDelta(
          songId: songId,
          seconds: totalSeconds,
          plays: totalPlays,
        );
        _onError?.call(e, st);
      }),
    );
  }

  void _requeueFailedDelta({
    required String songId,
    required int seconds,
    required int plays,
  }) {
    if (seconds > 0) {
      if (!_pendingSeconds.containsKey(songId) &&
          _pendingSeconds.length >= _maxPendingSongs) {
        _pendingSeconds.remove(_pendingSeconds.keys.first);
      }
      _pendingSeconds[songId] = (_pendingSeconds[songId] ?? 0) + seconds;
    }
    if (plays > 0) {
      if (!_pendingPlays.containsKey(songId) &&
          _pendingPlays.length >= _maxPendingSongs) {
        _pendingPlays.remove(_pendingPlays.keys.first);
      }
      _pendingPlays[songId] = (_pendingPlays[songId] ?? 0) + plays;
    }
  }
}
