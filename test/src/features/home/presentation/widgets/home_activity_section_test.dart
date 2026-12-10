import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/home/presentation/widgets/home_activity_section.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';

void main() {
  testWidgets('shows the empty activity state and period selector', (
    tester,
  ) async {
    ListeningStatsPeriod? selectedPeriod;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: HomeActivitySection(
            period: ListeningStatsPeriod.week,
            summary: const ListeningStatsSummary(
              period: ListeningStatsPeriod.week,
              listeningDuration: Duration.zero,
              plays: 0,
            ),
            series: const [],
            onPeriodChanged: (period) => selectedPeriod = period,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Listening activity will appear here as you play music.'),
      findsOneWidget,
    );
    expect(find.text('7 days'), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<ListeningStatsPeriod>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 days').last);
    await tester.pumpAndSettle();

    expect(selectedPeriod, ListeningStatsPeriod.month);
  });
}
