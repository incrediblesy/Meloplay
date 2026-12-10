import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:meloplay/src/features/lyrics/presentation/widgets/player_lyrics_action_bar.dart';

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: const [AppLocalizations.delegate],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('exposes relevant lyric actions and invokes callbacks', (
    tester,
  ) async {
    var shared = false;
    var reset = false;
    var searched = false;
    var edited = false;
    await tester.pumpWidget(
      _wrap(
        PlayerLyricsActionBar(
          sourceType: LyricsSourceType.userOverride,
          policy: OnlineLyricsPolicy.automatic,
          hasLyrics: true,
          centered: false,
          offsetMs: 500,
          offsetLabel: '+0.5s',
          onNudgeOffset: (_) {},
          onCycleFontScale: () {},
          onToggleAlignment: () {},
          onShare: () => shared = true,
          onResetOverride: () => reset = true,
          onSearchOnline: () => searched = true,
          onEdit: () => edited = true,
          showOffsetControls: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Share lyrics excerpt'));
    await tester.tap(find.byTooltip('Reset to default source'));
    await tester.tap(find.byTooltip('Search LRCLIB'));
    await tester.tap(find.byTooltip('Attach / Paste .lrc'));

    expect(shared, isTrue);
    expect(reset, isTrue);
    expect(searched, isTrue);
    expect(edited, isTrue);
    expect(find.text('-0.5s'), findsOneWidget);
    expect(find.text('+0.5s'), findsNWidgets(2));
  });

  testWidgets(
    'hides source-specific actions when lyrics and online are absent',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          PlayerLyricsActionBar(
            sourceType: LyricsSourceType.none,
            policy: OnlineLyricsPolicy.off,
            hasLyrics: false,
            centered: true,
            offsetMs: 0,
            offsetLabel: '0.0s',
            onNudgeOffset: (_) {},
            onCycleFontScale: () {},
            onToggleAlignment: () {},
            onShare: () {},
            onResetOverride: () {},
            onSearchOnline: () {},
            onEdit: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byTooltip('Share lyrics excerpt'), findsNothing);
      expect(find.byTooltip('Reset to default source'), findsNothing);
      expect(find.byTooltip('Search LRCLIB'), findsNothing);
      expect(find.byTooltip('Attach / Paste .lrc'), findsOneWidget);
    },
  );
}
