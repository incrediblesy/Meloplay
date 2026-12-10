import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/presentation/songs/song_selection_bar.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [AppLocalizations.delegate],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('SongSelectionHeaderBar & SongSelectionActionBar', () {
    testWidgets('header bar displays count and invokes close & select-all', (
      tester,
    ) async {
      var closed = false;
      var toggledAll = false;

      await tester.pumpWidget(
        _wrap(
          SongSelectionHeaderBar(
            selectedCount: 3,
            allSelected: false,
            onClose: () => closed = true,
            onToggleSelectAll: () => toggledAll = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('3 selected'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.tap(find.text('All'));
      expect(closed, isTrue);
      expect(toggledAll, isTrue);
    });

    testWidgets(
      'action bar shows 5 labeled actions including Share and disables while busy',
      (tester) async {
        final calls = <String>[];

        await tester.pumpWidget(
          _wrap(
            SongSelectionActionBar(
              hasSelection: true,
              isBusy: false,
              onPlayNext: () => calls.add('playNext'),
              onAddToQueue: () => calls.add('queue'),
              onAddToPlaylist: () => calls.add('playlist'),
              onShare: () => calls.add('share'),
              onDelete: () => calls.add('delete'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Play Next'), findsOneWidget);
        expect(find.text('Queue'), findsOneWidget);
        expect(find.text('Playlist'), findsOneWidget);
        expect(find.text('Share'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);

        await tester.tap(find.text('Play Next'));
        await tester.tap(find.text('Queue'));
        await tester.tap(find.text('Playlist'));
        await tester.tap(find.text('Share'));
        await tester.tap(find.text('Delete'));

        expect(calls, ['playNext', 'queue', 'playlist', 'share', 'delete']);

        // When busy, taps must be ignored (single-flight guard).
        calls.clear();
        await tester.pumpWidget(
          _wrap(
            SongSelectionActionBar(
              hasSelection: true,
              isBusy: true,
              onPlayNext: () => calls.add('playNext'),
              onAddToQueue: () => calls.add('queue'),
              onAddToPlaylist: () => calls.add('playlist'),
              onShare: () => calls.add('share'),
              onDelete: () => calls.add('delete'),
            ),
          ),
        );

        await tester.tap(find.text('Share'));
        await tester.tap(find.text('Delete'));
        expect(calls, isEmpty);
      },
    );

    testWidgets(
      'action bar shows Remove instead of Delete when onRemoveFromPlaylist is provided',
      (tester) async {
        var removedFromPlaylist = false;
        var deletedFromDevice = false;

        await tester.pumpWidget(
          _wrap(
            SongSelectionActionBar(
              hasSelection: true,
              isBusy: false,
              onPlayNext: () {},
              onAddToQueue: () {},
              onAddToPlaylist: () {},
              onShare: () {},
              onDelete: () => deletedFromDevice = true,
              onRemoveFromPlaylist: () => removedFromPlaylist = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Remove'), findsOneWidget);
        expect(find.text('Delete'), findsNothing);

        await tester.tap(find.text('Remove'));
        expect(removedFromPlaylist, isTrue);
        expect(deletedFromDevice, isFalse);
      },
    );
  });
}
