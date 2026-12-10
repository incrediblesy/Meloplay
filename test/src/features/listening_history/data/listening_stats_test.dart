import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';

void main() {
  group('ListeningStatsTracker (F4 recent albums & listening stats)', () {
    test('accumulates active playback ticks, ignores seek/suspend gaps, and flushes on pause', () {
      final tracker = ListeningStatsTracker();
      final t0 = DateTime(2026, 12, 9, 10, 0, 0);

      expect(tracker.recordTick(isPlaying: true, now: t0), 0);
      expect(
        tracker.recordTick(
          isPlaying: true,
          now: t0.add(const Duration(seconds: 3)),
        ),
        0,
      );
      // Large gap (e.g. OS suspend / 60s jump) must NOT fabricate 60s of listening.
      expect(
        tracker.recordTick(
          isPlaying: true,
          now: t0.add(const Duration(seconds: 63)),
        ),
        0,
      );
      expect(
        tracker.recordTick(
          isPlaying: true,
          now: t0.add(const Duration(seconds: 67)),
        ),
        0,
      );
      // Pausing flushes the 3s + 4s = 7s of real active listening.
      expect(
        tracker.recordTick(
          isPlaying: false,
          now: t0.add(const Duration(seconds: 68)),
        ),
        8,
      );
      // Duplicate paused ticks emit 0.
      expect(
        tracker.recordTick(
          isPlaying: false,
          now: t0.add(const Duration(seconds: 70)),
        ),
        0,
      );
    });

    test('accumulates sub-second 200ms positionStream ticks into accurate whole seconds', () {
      final tracker = ListeningStatsTracker();
      var ts = DateTime(2026, 12, 9, 10, 0, 0);

      // Simulate 25 ticks at 200ms intervals = 5.0 seconds total.
      for (var i = 0; i <= 25; i++) {
        tracker.recordTick(isPlaying: true, now: ts);
        ts = ts.add(const Duration(milliseconds: 200));
      }
      expect(tracker.recordTick(isPlaying: false, now: ts), 5);
    });

    test('summarizes day, week, and month buckets across day rollover and prunes >90d', () {
      final today = DateTime(2026, 12, 9, 14, 0);
      final twoDaysAgo = today.subtract(const Duration(days: 2));
      final twentyDaysAgo = today.subtract(const Duration(days: 20));
      final ancient = today.subtract(const Duration(days: 120));

      var buckets = <String, Map<String, int>>{};
      buckets = ListeningStatsTracker.recordIntoBuckets(
        buckets,
        addedSeconds: 300,
        addedPlays: 2,
        now: ancient,
      );
      buckets = ListeningStatsTracker.recordIntoBuckets(
        buckets,
        addedSeconds: 600,
        addedPlays: 3,
        now: twentyDaysAgo,
      );
      buckets = ListeningStatsTracker.recordIntoBuckets(
        buckets,
        addedSeconds: 400,
        addedPlays: 2,
        now: twoDaysAgo,
      );
      buckets = ListeningStatsTracker.recordIntoBuckets(
        buckets,
        addedSeconds: 200,
        addedPlays: 1,
        now: today,
      );

      // Ancient (>90 days) bucket is pruned.
      expect(
        buckets.containsKey(ListeningStatsTracker.dayKey(ancient)),
        isFalse,
      );

      final day = ListeningStatsTracker.summarize(
        buckets,
        ListeningStatsPeriod.day,
        now: today,
      );
      expect(day.listeningDuration, const Duration(seconds: 200));
      expect(day.plays, 1);

      final week = ListeningStatsTracker.summarize(
        buckets,
        ListeningStatsPeriod.week,
        now: today,
      );
      expect(week.listeningDuration, const Duration(seconds: 600));
      expect(week.plays, 3);

      final month = ListeningStatsTracker.summarize(
        buckets,
        ListeningStatsPeriod.month,
        now: today,
      );
      expect(month.listeningDuration, const Duration(seconds: 1200));
      expect(month.plays, 6);

      // Empty history returns zero cleanly.
      final empty = ListeningStatsTracker.summarize(
        null,
        ListeningStatsPeriod.month,
        now: today,
      );
      expect(empty.listeningDuration, Duration.zero);
      expect(empty.plays, 0);
    });

    test('deriveRecentAlbums preserves playback recency order and deduplicates by albumId', () {
      final songs = [
        SongModel({
          '_id': 1,
          'title': 'Track A1',
          'album': 'Discovery',
          'album_id': 10,
          'artist': 'Daft Punk',
        }),
        SongModel({
          '_id': 2,
          'title': 'Track A2',
          'album': 'Discovery',
          'album_id': 10,
          'artist': 'Daft Punk',
        }),
        SongModel({
          '_id': 3,
          'title': 'Unknown Album Track',
          'album': '<unknown>',
          'album_id': 0,
          'artist': 'Unknown',
        }),
        SongModel({
          '_id': 4,
          'title': 'Track B1',
          'album': 'Random Access Memories',
          'album_id': 20,
          'artist': 'Daft Punk',
        }),
      ];

      final albums = ListeningStatsTracker.deriveRecentAlbums(songs);
      expect(albums, hasLength(2));
      expect(albums.first.albumId, 10);
      expect(albums.first.albumName, 'Discovery');
      expect(albums.first.representativeSong.id, 1);
      expect(albums.last.albumId, 20);
      expect(albums.last.albumName, 'Random Access Memories');
    });

    test('rejects invalid calendar dates (e.g. Feb 30), future buckets, and malformed values', () {
      final today = DateTime(2026, 12, 9, 12, 0);
      final buckets = <String, dynamic>{
        '2026-02-30': {'seconds': 500, 'plays': 2},
        '2025-02-29': {'seconds': 500, 'plays': 2},
        '2026-12-10': {'seconds': 500, 'plays': 2}, // Future relative to today
        'not-a-date': {'seconds': 500, 'plays': 2},
        '2026-12-09': {'seconds': double.nan, 'plays': -3},
        '2026-12-08': {'seconds': 120, 'plays': 1},
      };

      final cleaned = ListeningStatsTracker.recordIntoBuckets(
        buckets,
        addedSeconds: 30,
        addedPlays: 1,
        now: today,
      );

      expect(cleaned.containsKey('2026-02-30'), isFalse);
      expect(cleaned.containsKey('2025-02-29'), isFalse);
      expect(cleaned.containsKey('2026-12-10'), isFalse);
      expect(cleaned.containsKey('not-a-date'), isFalse);
      expect(cleaned['2026-12-08'], {'seconds': 120, 'plays': 1});
      expect(cleaned['2026-12-09'], {'seconds': 30, 'plays': 1});
    });

    test('splits listening seconds across local midnight boundaries', () {
      final afterMidnight = DateTime(2026, 12, 10, 0, 0, 20);
      final updated = ListeningStatsTracker.recordIntoBuckets(
        null,
        addedSeconds: 50,
        addedPlays: 1,
        now: afterMidnight,
      );

      expect(updated['2026-12-09'], {'seconds': 30, 'plays': 0});
      expect(updated['2026-12-10'], {'seconds': 20, 'plays': 1});
    });

    test('dailySeries returns chronological zero-filled entries for week and leap day', () {
      final leapEnd = DateTime(2024, 3, 2, 10, 0);
      final buckets = {
        '2024-02-29': {'seconds': 300, 'plays': 2},
        '2024-03-02': {'seconds': 120, 'plays': 1},
      };

      final series = ListeningStatsTracker.dailySeries(
        buckets,
        ListeningStatsPeriod.week,
        now: leapEnd,
      );

      expect(series, hasLength(7));
      expect(series.first.dayKey, '2024-02-25');
      expect(series[4].dayKey, '2024-02-29');
      expect(series[4].seconds, 300);
      expect(series[4].plays, 2);
      expect(series[5].dayKey, '2024-03-01');
      expect(series[5].seconds, 0);
      expect(series.last.dayKey, '2024-03-02');
      expect(series.last.seconds, 120);
    });

    test('summarizePreviousPeriod computes real prior-window totals for day and week', () {
      final now = DateTime(2026, 12, 10, 14, 0, 0);
      final buckets = <String, Map<String, int>>{
        '2026-12-10': {'seconds': 600, 'plays': 6},
        '2026-12-09': {'seconds': 300, 'plays': 3},
        '2026-12-02': {'seconds': 400, 'plays': 4},
      };

      final prevDay = ListeningStatsTracker.summarizePreviousPeriod(
        buckets,
        ListeningStatsPeriod.day,
        now: now,
      );
      expect(prevDay.listeningDuration, const Duration(seconds: 300));
      expect(prevDay.plays, 3);

      final prevWeek = ListeningStatsTracker.summarizePreviousPeriod(
        buckets,
        ListeningStatsPeriod.week,
        now: now,
      );
      expect(prevWeek.listeningDuration, const Duration(seconds: 400));
      expect(prevWeek.plays, 4);
    });
  });
}
