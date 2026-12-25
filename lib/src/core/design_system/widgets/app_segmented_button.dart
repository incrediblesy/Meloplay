import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Consistent Material 3 [SegmentedButton] styling matching Meloplay's
/// card surfaces, borders, and 14px pill radius.
ButtonStyle appSegmentedButtonStyle(BuildContext context) {
  final colorScheme = Theme.of(context).colorScheme;
  return SegmentedButton.styleFrom(
    backgroundColor: ThemeColors.cardSurface(context),
    selectedBackgroundColor: colorScheme.primary,
    selectedForegroundColor: colorScheme.onPrimary,
    foregroundColor: colorScheme.onSurface,
    side: BorderSide(color: ThemeColors.borderColor(context)),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
  );
}
