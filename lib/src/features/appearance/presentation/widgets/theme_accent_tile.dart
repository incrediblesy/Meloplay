import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

String accentLabel(BuildContext context, AppAccent accent) {
  final l10n = AppLocalizations.of(context);
  final key = switch (accent.name) {
    'Violet' => 'accentViolet',
    'Ocean' => 'accentOcean',
    'Emerald' => 'accentEmerald',
    'Sunset' => 'accentSunset',
    'Amber' => 'accentAmber',
    'Rose' => 'accentRose',
    'Crimson' => 'accentCrimson',
    'Cyan' => 'accentCyan',
    'Indigo' => 'accentIndigo',
    'Lime' => 'accentLime',
    'Monochrome' => 'accentMonochrome',
    _ => null,
  };
  return key == null ? accent.name : l10n.tr(key);
}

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
        ? (isDark ? AppArtworkColors.foreground : AppArtworkColors.background)
        : accent.seedColor;
    final checkColor = isMonochrome
        ? (isDark ? AppArtworkColors.background : AppArtworkColors.foreground)
        : (accent.seedColor.computeLuminance() > 0.45
              ? AppArtworkColors.background
              : AppArtworkColors.foreground);

    final label = accentLabel(context, accent);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: isSelected
            ? swatchHighlight.withValues(alpha: isMonochrome ? 0.12 : 0.16)
            : ThemeColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: AnimatedContainer(
              duration: reduceMotion ? Duration.zero : AppMotion.emphasized,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.smLg,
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
                    width: AppSizing.size24,
                    height: AppSizing.size24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isMonochrome ? null : accent.seedColor,
                      gradient: isMonochrome
                          ? const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              stops: [0.5, 0.5],
                              colors: [
                                AppArtworkColors.foreground,
                                Color(0xFF18181B),
                              ],
                            )
                          : null,
                      border: isMonochrome
                          ? Border.all(
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.25,
                              ),
                              width: AppSizing.strokeThin,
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
                                        ? AppArtworkColors.highlight(0.92)
                                        : AppArtworkColors.scrim(0.88),
                                  )
                                : null,
                            child: Icon(
                              Icons.check_rounded,
                              size: AppSizing.size15,
                              color: checkColor,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: AppSpacing.smLg),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppSizing.font13,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
