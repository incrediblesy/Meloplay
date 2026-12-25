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

Future<void> _chooseFromOverflow(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Options'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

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

    await _chooseFromOverflow(tester, 'Share lyrics excerpt');
    await _chooseFromOverflow(tester, 'Reset to default source');
    await _chooseFromOverflow(tester, 'Search LRCLIB');
    await _chooseFromOverflow(tester, 'Attach / Paste .lrc');

    expect(shared, isTrue);
    expect(reset, isTrue);
    expect(searched, isTrue);
    expect(edited, isTrue);
    expect(find.text('-0.5s'), findsOneWidget);
    expect(find.text('+0.5s'), findsNWidgets(2));
  });

  testWidgets('keeps every inline control at a 48dp touch target', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        PlayerLyricsActionBar(
          sourceType: LyricsSourceType.embedded,
          policy: OnlineLyricsPolicy.automatic,
          hasLyrics: true,
          centered: false,
          offsetMs: 0,
          offsetLabel: '0.0s',
          onNudgeOffset: (_) {},
          onCycleFontScale: () {},
          onToggleAlignment: () {},
          onShare: () {},
          onResetOverride: () {},
          onSearchOnline: () {},
          onEdit: () {},
          showOffsetControls: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final tooltip in ['Lyrics text size', 'Lyrics alignment', 'Options']) {
      final size = tester.getSize(find.byTooltip(tooltip));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }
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

      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();

      expect(find.text('Share lyrics excerpt'), findsNothing);
      expect(find.text('Reset to default source'), findsNothing);
      expect(find.text('Search LRCLIB'), findsNothing);
      expect(find.text('Attach / Paste .lrc'), findsOneWidget);
    },
  );

  testWidgets('narrow width keeps badge and offset controls overflow-free', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: PlayerLyricsActionBar(
              sourceType: LyricsSourceType.embedded,
              policy: OnlineLyricsPolicy.automatic,
              hasLyrics: true,
              centered: false,
              offsetMs: 500,
              offsetLabel: '+0.5s',
              badge: 'Embedded ? Synced lyrics',
              onNudgeOffset: (_) {},
              onCycleFontScale: () {},
              onToggleAlignment: () {},
              onShare: () {},
              onResetOverride: () {},
              onSearchOnline: () {},
              onEdit: () {},
              showOffsetControls: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('-0.5s'), findsOneWidget);
    expect(find.byTooltip('Options'), findsOneWidget);
  });
}
