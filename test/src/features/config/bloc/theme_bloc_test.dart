import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('ThemeBloc', () {
    test(
      'initializes with Violet accent, system mode, and non-AMOLED by default',
      () {
        final storage = FakeAppStorage();
        final bloc = ThemeBloc(storage: storage);

        expect(bloc.state.accentName, AppAccents.violet.name);
        expect(bloc.state.themeMode, ThemeMode.system);
        expect(bloc.state.amoledBlack, false);
        bloc.close();
      },
    );

    test(
      'reads persisted theme mode, accent, and AMOLED flag from storage',
      () async {
        final storage = FakeAppStorage();
        await storage.setValue(HiveBox.themeKey, AppAccents.emerald.name);
        await storage.setValue(HiveBox.themeModeKey, ThemeMode.dark.index);
        await storage.setValue(HiveBox.amoledBlackKey, true);
        final bloc = ThemeBloc(storage: storage);

        expect(bloc.state.accentName, AppAccents.emerald.name);
        expect(bloc.state.themeMode, ThemeMode.dark);
        expect(bloc.state.amoledBlack, true);
        await bloc.close();
      },
    );

    test(
      'ChangeThemeMode, ChangeAccent, and ToggleAmoledBlack persist state',
      () async {
        final storage = FakeAppStorage();
        final bloc = ThemeBloc(storage: storage);

        bloc.add(ChangeThemeMode(ThemeMode.light));
        bloc.add(ChangeAccent(AppAccents.ocean.name));
        bloc.add(ToggleAmoledBlack(true));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.themeMode, ThemeMode.light);
        expect(bloc.state.accentName, AppAccents.ocean.name);
        expect(bloc.state.amoledBlack, true);
        expect(
          storage.getValue<int>(HiveBox.themeModeKey, defaultValue: 0),
          ThemeMode.light.index,
        );
        expect(
          storage.getValue<String>(HiveBox.themeKey, defaultValue: ''),
          AppAccents.ocean.name,
        );
        expect(
          storage.getValue<bool>(HiveBox.amoledBlackKey, defaultValue: false),
          true,
        );
        await bloc.close();
      },
    );

    test(
      'ToggleDynamicColor persists and hydrates Material You flag',
      () async {
        final storage = FakeAppStorage();
        final bloc = ThemeBloc(storage: storage);

        expect(bloc.state.useDynamicColor, false);

        bloc.add(ToggleDynamicColor(true));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.useDynamicColor, true);
        expect(
          storage.getValue<bool>(HiveBox.dynamicColorKey, defaultValue: false),
          true,
        );
        await bloc.close();

        final hydrated = ThemeBloc(storage: storage);
        expect(hydrated.state.useDynamicColor, true);
        await hydrated.close();
      },
    );

    test('custom seed color, solid player background, compact density, and reduced motion persist and rehydrate', () async {
      final storage = FakeAppStorage();
      final bloc = ThemeBloc(storage: storage);

      bloc.add(SetCustomSeedColor(0x0012ABCD));
      bloc.add(TogglePlayerBackgroundSolid(true));
      bloc.add(ToggleCompactDensity(true));
      bloc.add(ToggleReducedMotion(true));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.customSeedColorValue, 0xFF12ABCD);
      expect(bloc.state.playerBackgroundSolid, isTrue);
      expect(bloc.state.compactDensity, isTrue);
      expect(bloc.state.reducedMotion, isTrue);
      await bloc.close();

      // Restart / rehydrate from storage.
      final hydrated = ThemeBloc(storage: storage);
      expect(hydrated.state.customSeedColorValue, 0xFF12ABCD);
      expect(hydrated.state.playerBackgroundSolid, isTrue);
      expect(hydrated.state.compactDensity, isTrue);
      expect(hydrated.state.reducedMotion, isTrue);

      // Selecting a preset accent clears custom seed color cleanly.
      hydrated.add(ChangeAccent(AppAccents.emerald.name));
      await Future<void>.delayed(Duration.zero);
      expect(hydrated.state.customSeedColorValue, isNull);
      expect(hydrated.state.accentName, AppAccents.emerald.name);
      await hydrated.close();
    });

    test('player style, floating mini-player, and startup destination persist and rehydrate', () async {
      final storage = FakeAppStorage();
      final bloc = ThemeBloc(storage: storage);

      expect(bloc.state.playerStyle, PlayerStyle.classic);
      expect(bloc.state.floatingMiniPlayer, isFalse);
      expect(bloc.state.startupDestination, 'library');

      bloc.add(ChangePlayerStyle(PlayerStyle.vinyl));
      bloc.add(ToggleFloatingMiniPlayer(true));
      bloc.add(ChangeStartupDestination('home'));
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.playerStyle, PlayerStyle.vinyl);
      expect(bloc.state.floatingMiniPlayer, isTrue);
      expect(bloc.state.startupDestination, 'home');
      await bloc.close();

      final hydrated = ThemeBloc(storage: storage);
      expect(hydrated.state.playerStyle, PlayerStyle.vinyl);
      expect(hydrated.state.floatingMiniPlayer, isTrue);
      expect(hydrated.state.startupDestination, 'home');
      await hydrated.close();
    });
  });
}
