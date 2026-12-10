import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/search/presentation/widgets/search_history_panel.dart';

void main() {
  testWidgets('recent terms can be selected, removed, and cleared', (
    tester,
  ) async {
    String? selected;
    String? removed;
    var cleared = false;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SearchHistoryPanel(
            history: const ['Ambient', 'Jazz'],
            onClear: () => cleared = true,
            onRemove: (term) => removed = term,
            onSelect: (term) => selected = term,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ambient'));
    expect(selected, 'Ambient');

    await tester.tap(find.byIcon(Icons.close_rounded).first);
    expect(removed, 'Ambient');

    await tester.tap(find.text('Clear'));
    expect(cleared, isTrue);
  });
}
