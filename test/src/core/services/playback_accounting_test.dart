import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/services/audio/playback_accounting.dart';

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

      // Occurrence 0 of song '7' plays for 4s.
      coordinator.onPlaybackState(
        songId: '7',
        queueIndex: 0,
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
        isPlaying: true,
        processingState: ProcessingState.ready,
        isLoadingSequence: false,
        position: const Duration(seconds: 4),
        trackDuration: const Duration(minutes: 3),
      );

      // Handoff to occurrence 1 of the SAME song '7' at index 1.
      coordinator.onPlaybackState(
        songId: '7',
        queueIndex: 1,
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
  });
}
