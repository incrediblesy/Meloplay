import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/presentation/collections/collection_browse_layout.dart';

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: const [AppLocalizations.delegate],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('renders adaptive grid and reports header actions', (
    tester,
  ) async {
    var sortCount = 0;
    var toggleCount = 0;
    await tester.pumpWidget(
      _wrap(
        CollectionBrowseLayout(
          controller: null,
          summary: '3 albums',
          sortLabel: 'Name A-Z',
          isGridView: true,
          onSort: () => sortCount++,
          onToggleView: () => toggleCount++,
          crossAxisCount: 3,
          crossAxisSpacing: 14,
          mainAxisSpacing: 18,
          gridItemExtent: 180,
          listItemExtent: 80,
          itemCount: 3,
          gridItemBuilder: (_, index) => Text('Grid $index'),
          listItemBuilder: (_, index) => Text('List $index'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.byType(SliverFixedExtentList), findsNothing);
    expect(find.text('Grid 0'), findsOneWidget);

    await tester.tap(find.text('Name A-Z'));
    await tester.tap(find.byTooltip('List view'));
    expect(sortCount, 1);
    expect(toggleCount, 1);
  });

  testWidgets('renders fixed-extent rows in list mode', (tester) async {
    await tester.pumpWidget(
      _wrap(
        CollectionBrowseLayout(
          controller: null,
          summary: '3 artists',
          sortLabel: 'Name A-Z',
          isGridView: false,
          onSort: () {},
          onToggleView: () {},
          crossAxisCount: 3,
          crossAxisSpacing: 14,
          mainAxisSpacing: 18,
          gridItemExtent: 180,
          listItemExtent: 80,
          itemCount: 3,
          gridItemBuilder: (_, index) => Text('Grid $index'),
          listItemBuilder: (_, index) => Text('Row $index'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SliverFixedExtentList), findsOneWidget);
    expect(find.byType(SliverGrid), findsNothing);
    expect(find.text('Row 0'), findsOneWidget);
  });
}
