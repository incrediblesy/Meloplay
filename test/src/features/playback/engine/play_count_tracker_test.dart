import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/playback/engine/play_count_tracker.dart';

void main() {
  group('PlayCountTracker', () {
    test('counts once after 10 seconds of active playback', () {
      final tracker = PlayCountTracker();
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: Duration.zero,
          trackDuration: const Duration(minutes: 3),
          now: t0,
        ),
        isFalse,
      );

      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 9),
          trackDuration: const Duration(minutes: 3),
          now: t0.add(const Duration(seconds: 9)),
        ),
        isFalse,
      );

      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 10),
          trackDuration: const Duration(minutes: 3),
          now: t0.add(const Duration(seconds: 10)),
        ),
        isTrue,
      );

      // Subsequent updates in the same play do not double-count.
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 30),
          trackDuration: const Duration(minutes: 3),
          now: t0.add(const Duration(seconds: 30)),
        ),
        isFalse,
      );
    });

    test('rapidly skipping tracks does not count unplayed tracks', () {
      final tracker = PlayCountTracker();
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      for (var i = 1; i <= 5; i++) {
        expect(
          tracker.update(
            songId: '$i',
            isPlaying: true,
            position: Duration.zero,
            trackDuration: const Duration(minutes: 3),
            now: t0.add(Duration(seconds: i)),
          ),
          isFalse,
        );
      }
    });

    test('accumulates listening time across pause and resume without double-counting', () {
      final tracker = PlayCountTracker();
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      // Start playing.
      tracker.update(
        songId: '1',
        isPlaying: true,
        position: Duration.zero,
        trackDuration: const Duration(minutes: 3),
        now: t0,
      );

      // Pause at 4s.
      expect(
        tracker.update(
          songId: '1',
          isPlaying: false,
          position: const Duration(seconds: 4),
          trackDuration: const Duration(minutes: 3),
          now: t0.add(const Duration(seconds: 4)),
        ),
        isFalse,
      );

      // Resume 1 hour later.
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 4),
          trackDuration: const Duration(minutes: 3),
          now: t0.add(const Duration(hours: 1)),
        ),
        isFalse,
      );

      // 5s after resume (9s total) -> not yet.
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 9),
          trackDuration: const Duration(minutes: 3),
          now: t0.add(const Duration(hours: 1, seconds: 5)),
        ),
        isFalse,
      );

      // 6s after resume (10s total) -> counts!
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 10),
          trackDuration: const Duration(minutes: 3),
          now: t0.add(const Duration(hours: 1, seconds: 6)),
        ),
        isTrue,
      );

      // Pausing and resuming again does not recount.
      tracker.update(
        songId: '1',
        isPlaying: false,
        position: const Duration(seconds: 12),
        trackDuration: const Duration(minutes: 3),
        now: t0.add(const Duration(hours: 1, seconds: 8)),
      );
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 12),
          trackDuration: const Duration(minutes: 3),
          now: t0.add(const Duration(hours: 1, seconds: 20)),
        ),
        isFalse,
      );
    });

    test('counts repeat-one / replay when track loops back to start', () {
      final tracker = PlayCountTracker();
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      // First play.
      tracker.update(
        songId: '1',
        isPlaying: true,
        position: Duration.zero,
        trackDuration: const Duration(seconds: 30),
        now: t0,
      );
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 10),
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 10)),
        ),
        isTrue,
      );

      // Reaches near end.
      tracker.update(
        songId: '1',
        isPlaying: true,
        position: const Duration(seconds: 29),
        trackDuration: const Duration(seconds: 30),
        now: t0.add(const Duration(seconds: 29)),
      );

      // Loops back to start (position < 2s after >= 3s).
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: Duration.zero,
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 30)),
        ),
        isFalse,
      );

      // Second play reaches 10s -> counts again!
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 10),
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 40)),
        ),
        isTrue,
      );
    });

    test('uses half-duration threshold for short tracks', () {
      final tracker = PlayCountTracker();
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      tracker.update(
        songId: 'short',
        isPlaying: true,
        position: Duration.zero,
        trackDuration: const Duration(seconds: 6),
        now: t0,
      );

      expect(
        tracker.update(
          songId: 'short',
          isPlaying: true,
          position: const Duration(seconds: 2),
          trackDuration: const Duration(seconds: 6),
          now: t0.add(const Duration(seconds: 2)),
        ),
        isFalse,
      );

      expect(
        tracker.update(
          songId: 'short',
          isPlaying: true,
          position: const Duration(seconds: 3),
          trackDuration: const Duration(seconds: 6),
          now: t0.add(const Duration(seconds: 3)),
        ),
        isTrue,
      );
    });

    test('counts replay after track finishes and seeks to 0 while paused', () {
      final tracker = PlayCountTracker();
      final t0 = DateTime(2026, 1, 1, 12, 0, 0);

      // First play counts at 10s and plays to end (30s).
      tracker.update(
        songId: '1',
        isPlaying: true,
        position: Duration.zero,
        trackDuration: const Duration(seconds: 30),
        now: t0,
      );
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 10),
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 10)),
        ),
        isTrue,
      );
      tracker.update(
        songId: '1',
        isPlaying: false,
        position: const Duration(seconds: 30),
        trackDuration: const Duration(seconds: 30),
        now: t0.add(const Duration(seconds: 30)),
      );

      // User presses Play -> player seeks to 0:00 while still paused, then plays.
      expect(
        tracker.update(
          songId: '1',
          isPlaying: false,
          position: Duration.zero,
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 35)),
        ),
        isFalse,
      );
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: Duration.zero,
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 36)),
        ),
        isFalse,
      );
      expect(
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 10),
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 46)),
        ),
        isTrue,
      );
    });

    test(
      'counts LoopMode.one replay even if isPlaying briefly dips false on wrap',
      () {
        final tracker = PlayCountTracker();
        final t0 = DateTime(2026, 1, 1, 12, 0, 0);

        tracker.update(
          songId: '1',
          isPlaying: true,
          position: Duration.zero,
          trackDuration: const Duration(seconds: 30),
          now: t0,
        );
        expect(
          tracker.update(
            songId: '1',
            isPlaying: true,
            position: const Duration(seconds: 10),
            trackDuration: const Duration(seconds: 30),
            now: t0.add(const Duration(seconds: 10)),
          ),
          isTrue,
        );
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: const Duration(seconds: 29),
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 29)),
        );

        // Brief false dip during loop wrap back to 0:00.
        tracker.update(
          songId: '1',
          isPlaying: false,
          position: Duration.zero,
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 30)),
        );
        tracker.update(
          songId: '1',
          isPlaying: true,
          position: Duration.zero,
          trackDuration: const Duration(seconds: 30),
          now: t0.add(const Duration(seconds: 30, milliseconds: 50)),
        );

        expect(
          tracker.update(
            songId: '1',
            isPlaying: true,
            position: const Duration(seconds: 10),
            trackDuration: const Duration(seconds: 30),
            now: t0.add(const Duration(seconds: 40, milliseconds: 50)),
          ),
          isTrue,
        );
      },
    );
  });
}
