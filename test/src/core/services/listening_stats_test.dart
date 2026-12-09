import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';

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
  });
}
