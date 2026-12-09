import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/playlists/presentation/listening_insights_page.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('ListeningInsightsPage (P03)', () {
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
