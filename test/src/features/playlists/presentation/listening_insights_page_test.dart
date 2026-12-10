import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/features/listening_history/data/listening_insights.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/listening_history/presentation/listening_insights_page.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/listening_insights_card.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('ListeningInsightsPage (P03)', () {
    test(
      'ranks complete artist and album groups before limiting tracks',
      () async {
        final storage = FakeAppStorage();
        final songs = [
          for (var id = 1; id <= 50; id++)
            SongModel({
              '_id': id,
              'title': 'Hit $id',
              'artist': id == 1 ? 'Shared Name' : 'Solo $id',
              'artist_id': id,
              'album': 'Shared Title',
              'album_artist': 'Solo $id',
              '_data': '/music/solo-$id/hit.mp3',
            }),
          for (var id = 51; id <= 110; id++)
            SongModel({
              '_id': id,
              'title': 'Deep cut $id',
              'artist': id.isEven ? 'Shared Name' : 'shared name',
              'artist_id': 999,
              'album': 'Shared Title',
              'album_artist': 'Shared Name',
              '_data': '/music/deep-cuts/$id.mp3',
            }),
        ];
        final counts = {
          for (var id = 1; id <= 110; id++) '$id': id <= 50 ? 3 : 2,
        };
        final now = DateTime.now();
        await storage.setValue(HiveBox.playCountsKey, counts);
        await storage.setValue(HiveBox.dailySongPlaysKey, {
          ListeningStatsTracker.dayKey(now): counts,
        });
        final repo = SongRepository(
          storage: storage,
          audioQuery: _FakeMediaLibrary(songs),
          playlistDb: PlaylistDB(),
        );
        for (final period in [
          ListeningStatsPeriod.week,
          ListeningStatsPeriod.allTime,
        ]) {
          final insights = await ListeningInsights.load(repo, period);
          expect(insights.tracks, hasLength(10));
          expect(insights.tracks.every((song) => song.id <= 50), isTrue);
          expect(insights.artists.first.artist.id, 999);
          expect(insights.artists.first.plays, 120);
          expect(insights.albums.first.album.artist, 'Shared Name');
          expect(insights.albums.first.plays, 120);
        }
      },
    );

    testWidgets(
      'displays real period metrics, switches periods, and clears activity',
      (tester) async {
        final storage = FakeAppStorage();
        final now = DateTime.now();
        final todayKey = ListeningStatsTracker.dayKey(now);
        final oldDay = ListeningStatsTracker.subtractCalendarDays(
          ListeningStatsTracker.calendarDay(now),
          10,
        );
        final oldKey = ListeningStatsTracker.dayKey(oldDay);

        await storage.setValue(HiveBox.listeningStatsKey, {
          todayKey: {'seconds': 300, 'plays': 2},
          oldKey: {'seconds': 900, 'plays': 5},
        });

        final repo = SongRepository(
          storage: storage,
          audioQuery: _EmptyMediaLibrary(),
          playlistDb: PlaylistDB(),
        );

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: ListeningInsightsPage(repository: repo),
          ),
        );
        await tester.pumpAndSettle();

        // Default 7-day window sees only today's 5 min / 2 plays.
        expect(find.text('5 min'), findsOneWidget);
        expect(find.text('2'), findsOneWidget);

        // Switch to 30 days -> 20 min / 7 plays.
        await tester.tap(find.text('30 days'));
        await tester.pumpAndSettle();
        expect(find.text('20 min'), findsOneWidget);
        expect(find.text('7'), findsOneWidget);

        // Clear activity with confirmation.
        await tester.tap(find.byIcon(Icons.delete_outline_rounded));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Clear activity').last);
        await tester.pumpAndSettle();

        expect(storage.getNullable<dynamic>(HiveBox.listeningStatsKey), isNull);
        expect(storage.getNullable<dynamic>(HiveBox.dailySongPlaysKey), isNull);
        final lifetime = repo.getListeningStats(ListeningStatsPeriod.allTime);
        expect(lifetime.listeningDuration, const Duration(minutes: 20));
        expect(lifetime.plays, 7);
      },
    );

    testWidgets(
      'filters top artists, top albums, and top tracks by Today, 7 days, 30 days, and All time',
      (tester) async {
        final storage = FakeAppStorage();
        final now = DateTime.now();
        final todayKey = ListeningStatsTracker.dayKey(now);
        final tenDaysAgoKey = ListeningStatsTracker.dayKey(
          ListeningStatsTracker.subtractCalendarDays(
            ListeningStatsTracker.calendarDay(now),
            10,
          ),
        );

        await storage.setValue(HiveBox.listeningStatsKey, {
          todayKey: {'seconds': 180, 'plays': 2},
          tenDaysAgoKey: {'seconds': 360, 'plays': 4},
        });
        await storage.setValue(HiveBox.dailySongPlaysKey, {
          todayKey: {'1': 2},
          tenDaysAgoKey: {'2': 4},
        });
        await storage.setValue(HiveBox.playCountsKey, {
          '1': 2,
          '2': 4,
          '3': 10, // older lifetime-only track
        });

        final songs = [
          SongModel({
            '_id': 1,
            'title': 'Today Track',
            'artist': 'Artist Today',
            'album': 'Album Today',
            '_data': '/music/1.mp3',
            'duration': 180000,
          }),
          SongModel({
            '_id': 2,
            'title': 'Month Track',
            'artist': 'Artist Month',
            'album': 'Album Month',
            '_data': '/music/2.mp3',
            'duration': 200000,
          }),
          SongModel({
            '_id': 3,
            'title': 'Legacy Track',
            'artist': 'Artist Legacy',
            'album': 'Album Legacy',
            '_data': '/music/3.mp3',
            'duration': 210000,
          }),
        ];

        final repo = SongRepository(
          storage: storage,
          audioQuery: _FakeMediaLibrary(songs),
          playlistDb: PlaylistDB(),
        );

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: const [AppLocalizations.delegate],
            supportedLocales: AppLocalizations.supportedLocales,
            home: ListeningInsightsPage(repository: repo),
          ),
        );
        await tester.pumpAndSettle();

        // Default 7-day window only shows Today Track / Artist Today / Album Today.
        expect(find.text('Artist Today'), findsWidgets);
        expect(find.text('Album Today'), findsWidgets);
        expect(find.text('Artist Month'), findsNothing);
        expect(find.text('Artist Legacy'), findsNothing);

        // 30 days includes Artist Month / Album Month, still excludes older lifetime-only Artist Legacy.
        await tester.tap(find.text('30 days'));
        await tester.pumpAndSettle();
        expect(find.text('Artist Month'), findsWidgets);
        expect(find.text('Album Month'), findsWidgets);
        expect(find.text('Artist Today'), findsWidgets);
        expect(find.text('Artist Legacy'), findsNothing);

        // All time shows lifetime Artist Legacy / Album Legacy too.
        await tester.tap(find.text('All time'));
        await tester.pumpAndSettle();
        expect(find.text('Artist Legacy'), findsWidgets);
        expect(find.text('Album Legacy'), findsWidgets);
        expect(
          find.descendant(
            of: find.byType(ListeningInsightsCard),
            matching: find.text('9 min'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}

class _EmptyMediaLibrary extends MediaLibrary {
  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async => const [];
}

class _FakeMediaLibrary extends MediaLibrary {
  _FakeMediaLibrary(this.songs);
  final List<SongModel> songs;

  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async => songs;
}
