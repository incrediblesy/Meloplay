import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/ranked_breakdown_card.dart';

void main() {
  testWidgets('renders ranked items and activates navigable rows', (
    tester,
  ) async {
    var opened = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: RankedBreakdownCard(
            title: 'Top artists',
            badge: '7 days',
            items: [
              (label: 'Artist A', subtitle: '', plays: 8, onTap: () {}),
              (
                label: 'Artist B',
                subtitle: '',
                plays: 3,
                onTap: () => opened = true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Top artists'), findsOneWidget);
    expect(find.text('Artist A'), findsOneWidget);
    expect(find.text('Artist B'), findsOneWidget);
    expect(find.text('8×'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNWidgets(2));

    await tester.tap(find.text('Artist B'));
    expect(opened, isTrue);
  });
}
