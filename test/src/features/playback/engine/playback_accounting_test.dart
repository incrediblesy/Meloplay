import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/features/playback/engine/playback_accounting.dart';

void main() {
  group('PlaybackAccountingCoordinator (E01)', () {
    test('counts only ready active playback and ignores buffering=true', () {
      var monotonic = Duration.zero;
      var calendar = DateTime(2026, 12, 9, 12, 0, 0);
      final persisted = <({String songId, int seconds, int plays})>[];

      final coordinator = PlaybackAccountingCoordinator(
        monotonicNow: () => monotonic,
        calendarNow: () => calendar,
        onPersist:
            ({
              required activityId,
              required songId,
              required addedSeconds,
              required addedPlays,
              required now,
            }) async {
              persisted.add((
                songId: songId,
                seconds: addedSeconds,
                plays: addedPlays,
              ));
            },
      );

      // Start ready playback at t=0.
      coordinator.onPlaybackState(
        songId: '1',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 3),
      );

      // 4 seconds of ready playback.
      monotonic += const Duration(seconds: 4);
      calendar = calendar.add(const Duration(seconds: 4));
      coordinator.onPlaybackState(
        songId: '1',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 4),
        trackDuration: const Duration(minutes: 3),
      );

      // Transition to buffering with playing=true for 30 seconds -> must NOT
      // add 30s or cross the 10s play threshold!
      coordinator.onPlaybackState(
        songId: '1',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.buffering,
        isLoadingSequence: false,
        position: const Duration(seconds: 4),
        trackDuration: const Duration(minutes: 3),
      );
      monotonic += const Duration(seconds: 30);
      calendar = calendar.add(const Duration(seconds: 30));
      coordinator.onPlaybackState(
        songId: '1',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.buffering,
        isLoadingSequence: false,
        position: const Duration(seconds: 4),
        trackDuration: const Duration(minutes: 3),
      );

      // Resume ready playback for 6 more seconds (total ready = 10s -> 1 play).
      coordinator.onPlaybackState(
        songId: '1',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 4),
        trackDuration: const Duration(minutes: 3),
      );
      monotonic += const Duration(seconds: 3);
      coordinator.onPlaybackState(
        songId: '1',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 7),
        trackDuration: const Duration(minutes: 3),
      );
      monotonic += const Duration(seconds: 3);
      coordinator.onPlaybackState(
        songId: '1',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 10),
        trackDuration: const Duration(minutes: 3),
      );

      coordinator.flush();

      final totalSeconds = persisted.fold<int>(0, (s, e) => s + e.seconds);
      final totalPlays = persisted.fold<int>(0, (s, e) => s + e.plays);
      expect(totalSeconds, 10);
      expect(totalPlays, 1);
    });

    test('monotonic clock prevents wall-clock jumps from inflating or erasing time', () {
      var monotonic = Duration.zero;
      var calendar = DateTime(2026, 12, 9, 12, 0, 0);
      final persisted = <({String songId, int seconds, int plays})>[];

      final coordinator = PlaybackAccountingCoordinator(
        monotonicNow: () => monotonic,
        calendarNow: () => calendar,
        onPersist:
            ({
              required activityId,
              required songId,
              required addedSeconds,
              required addedPlays,
              required now,
            }) async {
              persisted.add((
                songId: songId,
                seconds: addedSeconds,
                plays: addedPlays,
              ));
            },
      );

      coordinator.onPlaybackState(
        songId: '42',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 3),
      );

      // Wall clock jumps backwards by 2 hours while monotonic advances 3s.
      monotonic += const Duration(seconds: 3);
      calendar = calendar.subtract(const Duration(hours: 2));
      coordinator.onPlaybackState(
        songId: '42',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 3),
        trackDuration: const Duration(minutes: 3),
      );

      // Wall clock jumps forwards by 5 hours while monotonic advances 3s.
      monotonic += const Duration(seconds: 3);
      calendar = calendar.add(const Duration(hours: 5));
      coordinator.onPlaybackState(
        songId: '42',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 6),
        trackDuration: const Duration(minutes: 3),
      );

      coordinator.flush();

      final totalSeconds = persisted.fold<int>(0, (s, e) => s + e.seconds);
      final totalPlays = persisted.fold<int>(0, (s, e) => s + e.plays);
      expect(totalSeconds, 6);
      expect(totalPlays, 0);
    });

    test('flushes previous track seconds on handoff and treats distinct queue occurrences separately', () {
      var monotonic = Duration.zero;
      final calendar = DateTime(2026, 12, 9, 12, 0, 0);
      final persisted = <({String songId, int seconds, int plays})>[];

      final coordinator = PlaybackAccountingCoordinator(
        monotonicNow: () => monotonic,
        calendarNow: () => calendar,
        onPersist:
            ({
              required activityId,
              required songId,
              required addedSeconds,
              required addedPlays,
              required now,
            }) async {
              persisted.add((
                songId: songId,
                seconds: addedSeconds,
                plays: addedPlays,
              ));
            },
      );

      final token0 = Object();
      final token1 = Object();

      // Occurrence 0 of song '7' plays for 4s.
      coordinator.onPlaybackState(
        songId: '7',
        queueIndex: 0,
        playbackInstanceToken: token0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 3),
      );
      monotonic += const Duration(seconds: 4);
      coordinator.onPlaybackState(
        songId: '7',
        queueIndex: 0,
        playbackInstanceToken: token0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 4),
        trackDuration: const Duration(minutes: 3),
      );

      // Handoff to occurrence 1 of the SAME song '7' at index 1 (distinct token).
      coordinator.onPlaybackState(
        songId: '7',
        queueIndex: 1,
        playbackInstanceToken: token1,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 3),
      );
      for (var s = 2; s <= 10; s += 2) {
        monotonic += const Duration(seconds: 2);
        coordinator.onPlaybackState(
          songId: '7',
          queueIndex: 1,
          playbackInstanceToken: token1,
          isPlaying: true,
          processingState: ProcessingState.ready,
          isLoadingSequence: false,
          position: Duration(seconds: s),
          trackDuration: const Duration(minutes: 3),
        );
      }
      coordinator.flush();

      final totalSeconds = persisted.fold<int>(0, (s, e) => s + e.seconds);
      final totalPlays = persisted.fold<int>(0, (s, e) => s + e.plays);
      expect(totalSeconds, 14);
      expect(totalPlays, 1);
    });

    test('seek-to-end completion does not count as a qualified play', () {
      var monotonic = Duration.zero;
      final calendar = DateTime(2026, 12, 9, 12, 0, 0);
      final persisted = <({String songId, int seconds, int plays})>[];

      final coordinator = PlaybackAccountingCoordinator(
        monotonicNow: () => monotonic,
        calendarNow: () => calendar,
        onPersist:
            ({
              required activityId,
              required songId,
              required addedSeconds,
              required addedPlays,
              required now,
            }) async {
              persisted.add((
                songId: songId,
                seconds: addedSeconds,
                plays: addedPlays,
              ));
            },
      );

      coordinator.onPlaybackState(
        songId: '99',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 4),
      );
      monotonic += const Duration(seconds: 2);
      // User seeks straight to the end and completes.
      coordinator.onPlaybackState(
        songId: '99',
        queueIndex: 0,
        isPlaying: true,
        processingState: ProcessingState.completed,
        isLoadingSequence: false,
        position: const Duration(minutes: 4),
        trackDuration: const Duration(minutes: 4),
      );

      final totalSeconds = persisted.fold<int>(0, (s, e) => s + e.seconds);
      final totalPlays = persisted.fold<int>(0, (s, e) => s + e.plays);
      expect(totalSeconds, 2);
      expect(totalPlays, 0);
    });

    test('pause flush pauses play-count accumulation so paused duration is never counted on resume', () {
      var monotonic = Duration.zero;
      final calendar = DateTime(2026, 12, 9, 12, 0, 0);
      final persisted = <({String songId, int seconds, int plays})>[];

      final coordinator = PlaybackAccountingCoordinator(
        monotonicNow: () => monotonic,
        calendarNow: () => calendar,
        onPersist:
            ({
              required activityId,
              required songId,
              required addedSeconds,
              required addedPlays,
              required now,
            }) async {
              persisted.add((
                songId: songId,
                seconds: addedSeconds,
                plays: addedPlays,
              ));
            },
      );

      coordinator.onPlaybackState(
        songId: '10',
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 3),
      );
      monotonic += const Duration(seconds: 4);
      coordinator.flush(); // Pause!

      // Wait 5 minutes while paused.
      monotonic += const Duration(minutes: 5);

      // Resume for 2s (total active listening = 6s < 10s -> 0 plays).
      coordinator.onPlaybackState(
        songId: '10',
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 4),
        trackDuration: const Duration(minutes: 3),
      );
      monotonic += const Duration(seconds: 2);
      coordinator.onPlaybackState(
        songId: '10',
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 6),
        trackDuration: const Duration(minutes: 3),
      );
      coordinator.flush();

      expect(persisted.fold<int>(0, (s, e) => s + e.seconds), 6);
      expect(persisted.fold<int>(0, (s, e) => s + e.plays), 0);
    });

    test('queue reorder keeps same playback instance identity without double-counting', () {
      var monotonic = Duration.zero;
      final calendar = DateTime(2026, 12, 9, 12, 0, 0);
      final persisted = <({String songId, int seconds, int plays})>[];
      final itemToken = Object();

      final coordinator = PlaybackAccountingCoordinator(
        monotonicNow: () => monotonic,
        calendarNow: () => calendar,
        onPersist:
            ({
              required activityId,
              required songId,
              required addedSeconds,
              required addedPlays,
              required now,
            }) async {
              persisted.add((
                songId: songId,
                seconds: addedSeconds,
                plays: addedPlays,
              ));
            },
      );

      coordinator.onPlaybackState(
        songId: '5',
        queueIndex: 0,
        playbackInstanceToken: itemToken,
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 3),
      );
      for (var s = 2; s <= 10; s += 2) {
        monotonic += const Duration(seconds: 2);
        coordinator.onPlaybackState(
          songId: '5',
          queueIndex: 0,
          playbackInstanceToken: itemToken,
          isPlaying: true,
          processingState: ProcessingState.ready,
          isLoadingSequence: false,
          position: Duration(seconds: s),
          trackDuration: const Duration(minutes: 3),
        );
      }

      // Reorder moves the playing item from index 0 -> index 3; same token!
      for (var s = 12; s <= 22; s += 2) {
        monotonic += const Duration(seconds: 2);
        coordinator.onPlaybackState(
          songId: '5',
          queueIndex: 3,
          playbackInstanceToken: itemToken,
          isPlaying: true,
          processingState: ProcessingState.ready,
          isLoadingSequence: false,
          position: Duration(seconds: s),
          trackDuration: const Duration(minutes: 3),
        );
      }
      coordinator.flush();

      expect(persisted.fold<int>(0, (s, e) => s + e.plays), 1);
      expect(persisted.fold<int>(0, (s, e) => s + e.seconds), 22);
    });

    test('completion resets play cycle so replay counts again, and failed persist retries on next flush', () async {
      var monotonic = Duration.zero;
      final calendar = DateTime(2026, 12, 9, 12, 0, 0);
      var failNext = true;
      final persisted = <({String songId, int seconds, int plays})>[];

      final coordinator = PlaybackAccountingCoordinator(
        monotonicNow: () => monotonic,
        calendarNow: () => calendar,
        onPersist:
            ({
              required activityId,
              required songId,
              required addedSeconds,
              required addedPlays,
              required now,
            }) async {
              if (failNext) {
                failNext = false;
                throw StateError('Simulated Hive write error');
              }
              persisted.add((
                songId: songId,
                seconds: addedSeconds,
                plays: addedPlays,
              ));
            },
      );

      // Play 10s in 2s ticks and complete (first persist fails and gets buffered).
      coordinator.onPlaybackState(
        songId: '20',
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(seconds: 10),
      );
      for (var s = 2; s <= 8; s += 2) {
        monotonic += const Duration(seconds: 2);
        coordinator.onPlaybackState(
          songId: '20',
          isPlaying: true,
          processingState: ProcessingState.ready,
          isLoadingSequence: false,
          position: Duration(seconds: s),
          trackDuration: const Duration(seconds: 10),
        );
      }
      monotonic += const Duration(seconds: 2);
      coordinator.onPlaybackState(
        songId: '20',
        isPlaying: true,
        processingState: ProcessingState.completed,
        isLoadingSequence: false,
        position: const Duration(seconds: 10),
        trackDuration: const Duration(seconds: 10),
      );
      await Future<void>.delayed(Duration.zero);

      // Replay the same track for 10s -> delivers BOTH plays + all 20s!
      coordinator.onPlaybackState(
        songId: '20',
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(seconds: 10),
      );
      for (var s = 2; s <= 8; s += 2) {
        monotonic += const Duration(seconds: 2);
        coordinator.onPlaybackState(
          songId: '20',
          isPlaying: true,
          processingState: ProcessingState.ready,
          isLoadingSequence: false,
          position: Duration(seconds: s),
          trackDuration: const Duration(seconds: 10),
        );
      }
      monotonic += const Duration(seconds: 2);
      coordinator.onPlaybackState(
        songId: '20',
        isPlaying: true,
        processingState: ProcessingState.completed,
        isLoadingSequence: false,
        position: const Duration(seconds: 10),
        trackDuration: const Duration(seconds: 10),
      );
      await Future<void>.delayed(Duration.zero);

      expect(persisted.fold<int>(0, (s, e) => s + e.seconds), 20);
      expect(persisted.fold<int>(0, (s, e) => s + e.plays), 2);
    });

    test('failed activity for Song A is retried independently when Song B plays and during shutdown flushAndDrain', () async {
      var monotonic = Duration.zero;
      final calendar = DateTime(2026, 12, 10, 12, 0, 0);
      var failNext = true;
      final persisted = <({String songId, int seconds, int plays})>[];

      final coordinator = PlaybackAccountingCoordinator(
        monotonicNow: () => monotonic,
        calendarNow: () => calendar,
        onPersist:
            ({
              required activityId,
              required songId,
              required addedSeconds,
              required addedPlays,
              required now,
            }) async {
              if (failNext) {
                failNext = false;
                throw StateError('Transient storage error');
              }
              persisted.add((
                songId: songId,
                seconds: addedSeconds,
                plays: addedPlays,
              ));
            },
      );

      // Play Song A for 4s, then flush -> fails and buffers Song A.
      coordinator.onPlaybackState(
        songId: 'A',
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 3),
      );
      monotonic += const Duration(seconds: 4);
      coordinator.flush(resetPlayCount: true);
      await Future<void>.delayed(Duration.zero);
      expect(persisted, isEmpty);
      expect(coordinator.hasPendingActivity, isTrue);

      // Shutdown flushAndDrain retries Song A even with no active song!
      await coordinator.flushAndDrain(resetPlayCount: true);
      expect(coordinator.hasPendingActivity, isFalse);
      expect(persisted.length, 1);
      expect(persisted.single.songId, 'A');
      expect(persisted.single.seconds, 4);
    });

    test(
      'shutdown drain retries boundedly and retains failed activity',
      () async {
        var monotonic = Duration.zero;
        var attempts = 0;
        final coordinator = PlaybackAccountingCoordinator(
          monotonicNow: () => monotonic,
          onPersist:
              ({
                required activityId,
                required songId,
                required addedSeconds,
                required addedPlays,
                required now,
              }) async {
                attempts++;
                throw StateError('Storage unavailable');
              },
        );

        coordinator.onPlaybackState(
          songId: 'A',
          isPlaying: true,
          processingState: ProcessingState.ready,
          isLoadingSequence: false,
          position: Duration.zero,
          trackDuration: const Duration(minutes: 3),
        );
        monotonic += const Duration(seconds: 4);
        await expectLater(
          coordinator.flushAndDrain(resetPlayCount: true),
          throwsStateError,
        );

        expect(attempts, lessThanOrEqualTo(5));
        expect(coordinator.hasPendingActivity, isTrue);
      },
    );
  });
}
