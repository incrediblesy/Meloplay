import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';
import 'package:meloplay/src/core/theme/app_theme_data.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/themes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  group('Themes & AppThemeData', () {
    test('AppAccents resolves curated accents and legacy theme names', () {
      expect(AppAccents.values.length, 10);
      expect(AppAccents.byName('Unknown'), AppAccents.violet);
      expect(AppAccents.byName('Purple'), AppAccents.violet);
      expect(AppAccents.byName('Blue'), AppAccents.ocean);
      expect(AppAccents.byName('Green'), AppAccents.emerald);
    });

    test('AppThemeData.build works for every accent in light, dark, and AMOLED', () {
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
        expect(amoled.extension<MeloplayThemeExtension>()!.amoledBlack, true);
      }
    });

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
      expect(Themes.getThemeByName(WhiteTheme.name), isA<WhiteTheme>());
    });
  });
}
