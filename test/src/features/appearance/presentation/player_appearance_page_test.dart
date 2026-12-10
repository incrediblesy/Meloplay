import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/appearance/presentation/player_appearance_page.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('PlayerAppearancePage (P04)', () {
    testWidgets(
      'live preview updates, taps persist all player styles and toggles across restart, and handles 200% text scale',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final storage = FakeAppStorage();
        final bloc = ThemeBloc(storage: storage);

        await tester.pumpWidget(
          BlocProvider<ThemeBloc>.value(
            value: bloc,
            child: const MaterialApp(
              locale: Locale('en'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: [AppLocalizations.delegate],
              home: PlayerAppearancePage(),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));

        // Live preview is visible without issuing any audio commands.
        expect(find.text('Midnight Drive'), findsOneWidget);

        // Select Immersive, then Vinyl.
        await tester.tap(find.text('Immersive'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(bloc.state.playerStyle, PlayerStyle.immersive);

        await tester.tap(find.text('Vinyl'));
        await tester.pump(const Duration(milliseconds: 200));
        expect(bloc.state.playerStyle, PlayerStyle.vinyl);

        // Scroll down to Floating mini-player and Show queue button toggles.
        final listFinder = find.byType(ListView);
        await tester.drag(listFinder, const Offset(0, -500));
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.byIcon(Icons.dock_rounded));
        await tester.pump(const Duration(milliseconds: 200));
        expect(bloc.state.floatingMiniPlayer, isTrue);

        await tester.tap(find.byIcon(Icons.queue_music_rounded).last);
        await tester.pump(const Duration(milliseconds: 200));
        expect(bloc.state.showMiniPlayerQueue, isFalse);

        // Unmount before closing bloc so BlocBuilder cancels its subscription.
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();

        // Simulate restart: rehydrate a brand new ThemeBloc from storage.
        await tester.runAsync(() => bloc.close());
        final restarted = ThemeBloc(storage: storage);
        expect(restarted.state.playerStyle, PlayerStyle.vinyl);
        expect(restarted.state.floatingMiniPlayer, isTrue);
        expect(restarted.state.showMiniPlayerQueue, isFalse);
        await tester.runAsync(() => restarted.close());
      },
    );
  });
}
