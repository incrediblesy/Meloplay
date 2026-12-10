import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

class ThemeText {
  static Color getPrimaryColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? Colors.white : Colors.black87;
  }

  static Color getSecondaryColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: 0.7)
        : Colors.black87.withValues(alpha: 0.7);
  }

  static Color getHintColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: 0.5)
        : Colors.black87.withValues(alpha: 0.5);
  }

  static Color getDisabledColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark
        ? Colors.white.withValues(alpha: 0.3)
        : Colors.black87.withValues(alpha: 0.3);
  }

  static Color getTextColor(BuildContext context) {
    return ThemeColors.textColor(context);
  }
}
