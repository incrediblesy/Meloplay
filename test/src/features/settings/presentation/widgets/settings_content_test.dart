import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_content.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_group.dart';

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: const [AppLocalizations.delegate],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('filters setting titles and restores groups when cleared', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SettingsContent(
          embedded: true,
          groups: const [
            (
              title: 'Playback',
              rows: [
                SettingsRow(
                  icon: Icons.equalizer,
                  title: 'ReplayGain',
                  searchKeywords: ['volume normalization'],
                ),
                SettingsRow(icon: Icons.speed, title: 'Playback speed'),
              ],
            ),
          ],
          onFollowDeveloper: () {},
          onStarRepository: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('ReplayGain'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'normalization');
    await tester.pumpAndSettle();
    expect(find.text('ReplayGain'), findsOneWidget);
    expect(find.text('Playback speed'), findsNothing);

    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('ReplayGain'), findsOneWidget);
    expect(find.text('Playback speed'), findsOneWidget);
  });

  testWidgets('shows an empty result message for unmatched settings', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        SettingsContent(
          embedded: true,
          groups: const [],
          onFollowDeveloper: () {},
          onStarRepository: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'not found');
    await tester.pumpAndSettle();

    expect(find.text('No matching settings'), findsOneWidget);
    expect(find.text('Clear search'), findsOneWidget);
  });
}
