import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';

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

    test(
      'every PlayerStyle variant persists and rehydrates accurately',
      () async {
        for (final style in PlayerStyle.values) {
          final storage = FakeAppStorage();
          final bloc = ThemeBloc(storage: storage);
          bloc.add(ChangePlayerStyle(style));
          await Future<void>.delayed(Duration.zero);
          expect(bloc.state.playerStyle, style);
          await bloc.close();

          final rehydrated = ThemeBloc(storage: storage);
          expect(rehydrated.state.playerStyle, style);
          await rehydrated.close();
        }
      },
    );

    test('every DensityLevel variant persists and rehydrates and migrates legacy compactDensity', () async {
      // Legacy boolean migration.
      final legacyStorage = FakeAppStorage();
      await legacyStorage.setValue(HiveBox.compactDensityKey, true);
      final migrated = ThemeBloc(storage: legacyStorage);
      expect(migrated.state.densityLevel, DensityLevel.compact);
      expect(migrated.state.compactDensity, isTrue);
      await migrated.close();

      // Explicit 3-level persistence.
      for (final level in DensityLevel.values) {
        final storage = FakeAppStorage();
        final bloc = ThemeBloc(storage: storage);
        bloc.add(ChangeDensityLevel(level));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.densityLevel, level);
        await bloc.close();

        final rehydrated = ThemeBloc(storage: storage);
        expect(rehydrated.state.densityLevel, level);
        expect(rehydrated.state.compactDensity, level == DensityLevel.compact);
        await rehydrated.close();
      }
    });

    test(
      'playerBackgroundIntensity persists, clamps bounds, and rehydrates',
      () async {
        final storage = FakeAppStorage();
        final bloc = ThemeBloc(storage: storage);

        bloc.add(ChangePlayerBackgroundIntensity(0.35));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.playerBackgroundIntensity, closeTo(0.35, 0.001));

        bloc.add(ChangePlayerBackgroundIntensity(2.5));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.playerBackgroundIntensity, 1.0);

        bloc.add(ChangePlayerBackgroundIntensity(-0.5));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.playerBackgroundIntensity, 0.0);

        bloc.add(ChangePlayerBackgroundIntensity(0.85));
        await Future<void>.delayed(Duration.zero);
        await bloc.close();

        final rehydrated = ThemeBloc(storage: storage);
        expect(
          rehydrated.state.playerBackgroundIntensity,
          closeTo(0.85, 0.001),
        );
        await rehydrated.close();
      },
    );

    test('ApplyVisualStylePreset and ResetAppearanceDefaults persist and rehydrate', () async {
      final storage = FakeAppStorage();
      final bloc = ThemeBloc(storage: storage);

      bloc.add(ApplyVisualStylePreset(VisualStylePreset.amoledMinimal));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.amoledBlack, isTrue);
      expect(bloc.state.playerStyle, PlayerStyle.minimal);
      expect(bloc.state.playerBackgroundSolid, isTrue);

      bloc.add(ApplyVisualStylePreset(VisualStylePreset.artworkImmersive));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.useArtworkColor, isTrue);
      expect(bloc.state.playerStyle, PlayerStyle.immersive);
      expect(bloc.state.playerBackgroundSolid, isFalse);

      bloc.add(ResetAppearanceDefaults());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.playerStyle, PlayerStyle.classic);
      expect(bloc.state.densityLevel, DensityLevel.comfortable);
      expect(bloc.state.amoledBlack, isFalse);
      expect(bloc.state.useArtworkColor, isFalse);
      await bloc.close();

      final rehydrated = ThemeBloc(storage: storage);
      expect(rehydrated.state.playerStyle, PlayerStyle.classic);
      expect(rehydrated.state.densityLevel, DensityLevel.comfortable);
      expect(rehydrated.state.amoledBlack, isFalse);
      await rehydrated.close();
    });

    test(
      'ToggleMiniPlayerQueue persists, rehydrates, and resets to default true',
      () async {
        final storage = FakeAppStorage();
        final bloc = ThemeBloc(storage: storage);
        expect(bloc.state.showMiniPlayerQueue, isTrue);

        bloc.add(ToggleMiniPlayerQueue(false));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.showMiniPlayerQueue, isFalse);
        await bloc.close();

        final rehydrated = ThemeBloc(storage: storage);
        expect(rehydrated.state.showMiniPlayerQueue, isFalse);

        rehydrated.add(ResetAppearanceDefaults());
        await Future<void>.delayed(Duration.zero);
        expect(rehydrated.state.showMiniPlayerQueue, isTrue);
        await rehydrated.close();

        final afterReset = ThemeBloc(storage: storage);
        expect(afterReset.state.showMiniPlayerQueue, isTrue);
        await afterReset.close();
      },
    );
  });
}
