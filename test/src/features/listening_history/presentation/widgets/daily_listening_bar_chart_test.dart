import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/daily_listening_bar_chart.dart';

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: const [AppLocalizations.delegate],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: SizedBox(width: 320, height: 180, child: child)),
);

void main() {
  testWidgets('exposes accessible chart points and selects a bar', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final selected = <int>[];
    final series = [
      DailyListeningEntry(
        date: DateTime(2026, 12, 8),
        dayKey: '2026-12-08',
        seconds: 120,
        plays: 2,
      ),
      DailyListeningEntry(
        date: DateTime(2026, 12, 9),
        dayKey: '2026-12-09',
        seconds: 240,
        plays: 4,
      ),
    ];

    await tester.pumpWidget(
      _wrap(
        DailyListeningBarChart(
          series: series,
          selectedIndex: 1,
          onSelectBar: selected.add,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(RegExp('.*2 minutes, 2 plays')),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp('.*4 minutes, 4 plays')),
      findsOneWidget,
    );
    await tester.tap(find.byType(GestureDetector).last);
    expect(selected, [1]);
    semantics.dispose();
  });

  testWidgets('renders zero-activity points without division errors', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        DailyListeningBarChart(
          series: [
            DailyListeningEntry(
              date: DateTime(2026, 12, 10),
              dayKey: '2026-12-10',
              seconds: 0,
              plays: 0,
            ),
          ],
          selectedIndex: null,
          onSelectBar: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(DailyListeningBarChart), findsOneWidget);
  });
}
