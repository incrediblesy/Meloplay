import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

class ThemeAccentTile extends StatelessWidget {
  const ThemeAccentTile({
    super.key,
    required this.accent,
    required this.isSelected,
    required this.onTap,
  });

  final AppAccent accent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMonochrome = accent == AppAccents.monochrome;
    final swatchHighlight = isMonochrome
        ? (isDark ? Colors.white : Colors.black)
        : accent.seedColor;
    final checkColor = isMonochrome
        ? (isDark ? Colors.black : Colors.white)
        : (accent.seedColor.computeLuminance() > 0.45
              ? Colors.black
              : Colors.white);

    return Material(
      color: isSelected
          ? swatchHighlight.withValues(alpha: isMonochrome ? 0.12 : 0.16)
          : ThemeColors.cardSurface(context),
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(
              color: isSelected
                  ? swatchHighlight
                  : ThemeColors.borderColor(context),
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isMonochrome ? null : accent.seedColor,
                  gradient: isMonochrome
                      ? const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          stops: [0.5, 0.5],
                          colors: [Colors.white, Color(0xFF18181B)],
                        )
                      : null,
                  border: isMonochrome
                      ? Border.all(
                          color: colorScheme.onSurface.withValues(alpha: 0.25),
                          width: 1,
                        )
                      : null,
                ),
                child: isSelected
                    ? Container(
                        alignment: Alignment.center,
                        decoration: isMonochrome
                            ? BoxDecoration(
                                shape: BoxShape.circle,
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.92)
                                    : Colors.black.withValues(alpha: 0.88),
                              )
                            : null,
                        child: Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: checkColor,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  accent.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
