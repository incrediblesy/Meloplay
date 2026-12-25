import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class ThemeColors {
  static MeloplayThemeExtension _ext(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<MeloplayThemeExtension>() ??
        MeloplayThemeExtension.fromAccent(
          accent: AppAccents.violet,
          brightness: theme.brightness,
          colorScheme: theme.colorScheme,
        );
  }

  static Color surfaceColor(BuildContext context) => _ext(context).surfaceColor;

  static Color surfaceHoverColor(BuildContext context) =>
      _ext(context).surfaceHoverColor;

  static Color cardSurface(BuildContext context) => _ext(context).cardSurface;

  static Color miniPlayerSurface(BuildContext context) =>
      _ext(context).miniPlayerSurface;

  static Color navBarSurface(BuildContext context) =>
      _ext(context).navBarSurface;

  static Color borderColor(BuildContext context) => _ext(context).borderColor;

  static Color dividerColor(BuildContext context) => _ext(context).dividerColor;

  static Color iconColor(BuildContext context) => _ext(context).iconColor;

  static Color shadowColor(BuildContext context) => _ext(context).shadowColor;

  static Color overlayColor(BuildContext context) => _ext(context).overlayColor;

  static Color textColor(BuildContext context) => _ext(context).textColor;

  static LinearGradient gradient(BuildContext context) =>
      _ext(context).gradient;

  static Color primaryColor(BuildContext context) => _ext(context).primaryColor;

  static Color secondaryColor(BuildContext context) =>
      _ext(context).secondaryColor;

  static bool isAmoled(BuildContext context) => _ext(context).amoledBlack;

  static Color surfaceSubtle(BuildContext context) =>
      _ext(context).surfaceSubtle;

  static Color surfaceRaised(BuildContext context) =>
      _ext(context).surfaceRaised;

  static Color onSurfaceMuted(BuildContext context) =>
      _ext(context).onSurfaceMuted;

  static Color artworkScrim(BuildContext context) => _ext(context).artworkScrim;

  static Color activeTrackSurface(BuildContext context) =>
      _ext(context).activeTrackSurface;

  static Color dividerSubtle(BuildContext context) =>
      _ext(context).dividerSubtle;

  static Color inputFill(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.05);
  }
}
