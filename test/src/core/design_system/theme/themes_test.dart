import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/app_theme_data.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Themes & AppThemeData', () {
    test('AppAccents resolves curated accents and legacy theme names', () {
      expect(AppAccents.values.length, 11);
      expect(AppAccents.byName('Unknown'), AppAccents.violet);
      expect(AppAccents.byName('Purple'), AppAccents.violet);
      expect(AppAccents.byName('Blue'), AppAccents.ocean);
      expect(AppAccents.byName('Green'), AppAccents.emerald);
      expect(AppAccents.byName('Orange'), AppAccents.sunset);
    });

    test('Monochrome uses true grayscale neutral scheme', () {
      final dark = AppThemeData.build(
        accent: AppAccents.monochrome,
        brightness: Brightness.dark,
      );
      final light = AppThemeData.build(
        accent: AppAccents.monochrome,
        brightness: Brightness.light,
      );
      expect(
        dark.colorScheme.primary.r,
        closeTo(dark.colorScheme.primary.g, 0.01),
      );
      expect(
        dark.colorScheme.primary.g,
        closeTo(dark.colorScheme.primary.b, 0.01),
      );
      expect(
        light.colorScheme.primary.r,
        closeTo(light.colorScheme.primary.g, 0.01),
      );
      expect(
        light.colorScheme.primary.g,
        closeTo(light.colorScheme.primary.b, 0.01),
      );
    });

    test(
      'AppThemeData.build works for every accent in light, dark, and AMOLED',
      () {
        for (final accent in AppAccents.values) {
          final light = AppThemeData.build(
            accent: accent,
            brightness: Brightness.light,
          );
          final dark = AppThemeData.build(
            accent: accent,
            brightness: Brightness.dark,
          );
          final amoled = AppThemeData.build(
            accent: accent,
            brightness: Brightness.dark,
            amoledBlack: true,
          );

          expect(light.brightness, Brightness.light);
          expect(light.extension<MeloplayThemeExtension>(), isNotNull);
          expect(light.sliderTheme.activeTrackColor, isNot(Colors.white));

          expect(dark.brightness, Brightness.dark);
          expect(dark.extension<MeloplayThemeExtension>()!.amoledBlack, false);

          expect(amoled.scaffoldBackgroundColor, const Color(0xFF000000));
          final amoledExtension = amoled.extension<MeloplayThemeExtension>()!;
          expect(amoledExtension.amoledBlack, true);
          expect(amoledExtension.miniPlayerSurface, const Color(0xFF000000));
        }
      },
    );

    test('MeloplayThemeExtension lerp interpolates smoothly', () {
      final a = AppThemeData.build(
        accent: AppAccents.violet,
        brightness: Brightness.dark,
      ).extension<MeloplayThemeExtension>()!;
      final b = AppThemeData.build(
        accent: AppAccents.emerald,
        brightness: Brightness.light,
      ).extension<MeloplayThemeExtension>()!;

      final mid = a.lerp(b, 0.5);
      expect(mid, isA<MeloplayThemeExtension>());
      expect(mid.primaryColor, isNot(a.primaryColor));
    });
  });
}
