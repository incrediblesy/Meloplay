import 'package:material_ui/material_ui.dart';

class Themes {
  static final Map<String, AbstractThemeColor> _themes = {
    PurpleTheme.name: PurpleTheme(),
    BlueTheme.name: BlueTheme(),
    GreenTheme.name: GreenTheme(),
    OrangeTheme.name: OrangeTheme(),
    YellowTheme.name: YellowTheme(),
    TealTheme.name: TealTheme(),
    CyanTheme.name: CyanTheme(),
    LimeTheme.name: LimeTheme(),
    PinkTheme.name: PinkTheme(),
    RedTheme.name: RedTheme(),
    BlackTheme.name: BlackTheme(),
    WhiteTheme.name: WhiteTheme(),
    GrayTheme.name: GrayTheme(),
  };

  static List<AbstractThemeColor> get themes => _themes.values.toList();
  static List<String> get themeNames => _themes.keys.toList();

  static AbstractThemeColor getThemeByName(String name) {
    return _themes[name] ?? PurpleTheme();
  }

  static AbstractThemeColor getTheme() => PurpleTheme();
}

abstract class AbstractThemeColor {
  final String themeName;
  final Color primaryColor;
  final Color secondaryColor;

  const AbstractThemeColor({
    required this.themeName,
    required this.primaryColor,
    required this.secondaryColor,
  });

  ColorScheme get colorScheme =>
      ColorScheme.fromSeed(seedColor: secondaryColor, brightness: brightness);

  LinearGradient get gradient {
    if (brightness == Brightness.light) {
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.35, 1.0],
        colors: [
          Color.alphaBlend(
            secondaryColor.withValues(alpha: 0.08),
            const Color(0xFFF6F7FB),
          ),
          const Color(0xFFFAFAFC),
          const Color(0xFFFFFFFF),
        ],
      );
    }

    const baseSurface = Color(0xFF0B0B10);
    final topTint = Color.alphaBlend(
      secondaryColor.withValues(alpha: 0.18),
      const Color(0xFF101018),
    );
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: const [0.0, 0.32, 1.0],
      colors: [topTint, baseSurface, const Color(0xFF08080C)],
    );
  }

  Brightness get brightness;
}

class PurpleTheme extends AbstractThemeColor {
  static const String name = 'Purple';

  PurpleTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF0F0C29),
        secondaryColor: const Color(0xFF6A11CB),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class BlueTheme extends AbstractThemeColor {
  static const String name = 'Blue';

  BlueTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF0F2027),
        secondaryColor: const Color(0xFF00C6FF),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class GreenTheme extends AbstractThemeColor {
  static const String name = 'Green';

  GreenTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF0F2027),
        secondaryColor: const Color(0xFF1DB954),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class OrangeTheme extends AbstractThemeColor {
  static const String name = 'Orange';

  OrangeTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF1A1A1A),
        secondaryColor: const Color(0xFFFF8C42),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class YellowTheme extends AbstractThemeColor {
  static const String name = 'Yellow';

  YellowTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF1C1C1C),
        secondaryColor: const Color(0xFFFFC107),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class TealTheme extends AbstractThemeColor {
  static const String name = 'Teal';

  TealTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF0F2027),
        secondaryColor: const Color(0xFF00BFA6),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class CyanTheme extends AbstractThemeColor {
  static const String name = 'Cyan';

  CyanTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF0F2027),
        secondaryColor: const Color(0xFF00FFFF),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class LimeTheme extends AbstractThemeColor {
  static const String name = 'Lime';

  LimeTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF1C1C1C),
        secondaryColor: const Color(0xFFCDDC39),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class PinkTheme extends AbstractThemeColor {
  static const String name = 'Pink';

  PinkTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF1C1C1C),
        secondaryColor: const Color(0xFFFF4081),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class RedTheme extends AbstractThemeColor {
  static const String name = 'Red';

  RedTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF1A0000),
        secondaryColor: const Color(0xFFE10600),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class BlackTheme extends AbstractThemeColor {
  static const String name = 'Black';

  BlackTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF000000),
        secondaryColor: const Color(0xFF121212),
      );

  @override
  Brightness get brightness => Brightness.dark;
}

class WhiteTheme extends AbstractThemeColor {
  static const String name = 'White';

  WhiteTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFFF5F7FA),
        secondaryColor: const Color(0xFFE4E7EB),
      );

  @override
  Brightness get brightness => Brightness.light;
}

class GrayTheme extends AbstractThemeColor {
  static const String name = 'Gray';

  GrayTheme()
    : super(
        themeName: name,
        primaryColor: const Color(0xFF232526),
        secondaryColor: const Color(0xFF414345),
      );

  @override
  Brightness get brightness => Brightness.dark;
}
