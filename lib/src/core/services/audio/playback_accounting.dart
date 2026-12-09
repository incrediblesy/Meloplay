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
/// effective-playback predicate, monotonic elapsed time, and previous-track
/// flushing before queue/track transitions.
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

  final PersistPlaybackActivity _onPersist;
  final void Function(Object error, StackTrace stackTrace)? _onError;
  final Duration Function() _monotonicNow;
  final DateTime Function() _calendarNow;
  final PlayCountTracker _playCountTracker;
  final ListeningStatsTracker _statsTracker;

  String? _currentSongId;
  String? _currentInstanceKey;
  bool _wasEffectivelyPlaying = false;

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
  /// before transitioning to a new track/queue occurrence or non-ready state.
  void onPlaybackState({
    required String? songId,
    int? queueIndex,
    required bool isPlaying,
    required ProcessingState processingState,
    required bool isLoadingSequence,
    required Duration position,
    Duration? trackDuration,
  }) {
    final monotonicTs = DateTime.fromMillisecondsSinceEpoch(
      _monotonicNow().inMilliseconds,
    );
    final nextInstanceKey = (songId != null && songId.isNotEmpty)
        ? '${queueIndex ?? -1}_$songId'
        : null;
    final nextEffective = isEffectivelyPlaying(
      songId: songId,
      isPlaying: isPlaying,
      processingState: processingState,
      isLoadingSequence: isLoadingSequence,
    );

    final trackChanged = nextInstanceKey != _currentInstanceKey;
    final becameInactive =
        songId == null ||
        isLoadingSequence ||
        processingState == ProcessingState.idle ||
        processingState == ProcessingState.completed;

    if ((trackChanged || becameInactive) && _currentSongId != null) {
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
      if (trackChanged) {
        _playCountTracker.reset();
      }
    }

    if (becameInactive || nextInstanceKey == null) {
      _currentSongId = trackChanged ? songId : _currentSongId;
      _currentInstanceKey = nextInstanceKey;
      if (becameInactive && !nextEffective) {
        _statsTracker.reset();
      }
      return;
    }

    _currentSongId = songId;
    _currentInstanceKey = nextInstanceKey;

    final shouldCount = _playCountTracker.update(
      songId: nextInstanceKey,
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
    }
  }

  void _dispatchPersist({
    required String songId,
    required int addedSeconds,
    required int addedPlays,
    required DateTime now,
  }) {
    unawaited(
      _onPersist(
        songId: songId,
        addedSeconds: addedSeconds,
        addedPlays: addedPlays,
        now: now,
      ).catchError((Object e, StackTrace st) {
        _onError?.call(e, st);
      }),
    );
  }
}
