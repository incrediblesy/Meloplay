import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/widgets/app_surface_card.dart';

/// Compact tonal highlight card for built-in collections (Favorites, Recently
/// Played, Most Played, Recently Added).
class QuickCollectionCard extends StatelessWidget {
  const QuickCollectionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
    this.isWide = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;
  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.06 : 0.04),
      ThemeColors.surfaceSubtle(context),
    );

    final badge = Container(
      width: AppSizing.size36,
      height: AppSizing.size36,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.16 : 0.12),
        borderRadius: BorderRadius.circular(AppRadius.artwork),
      ),
      child: Icon(icon, color: accent, size: AppSizing.size18),
    );

    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppSizing.font13,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: AppSpacing.hairlinePlus),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppSizing.font11,
            color: ThemeColors.onSurfaceMuted(context),
          ),
        ),
      ],
    );

    return AppSurfaceCard(
      color: bg,
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.smLg,
            vertical: AppSpacing.smLg,
          ),
          child: Row(
            children: [
              badge,
              const SizedBox(width: AppSpacing.smLg),
              Expanded(child: texts),
              if (isWide)
                Icon(
                  Icons.chevron_right_rounded,
                  size: AppSizing.size20,
                  color: ThemeColors.onSurfaceMuted(context),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
