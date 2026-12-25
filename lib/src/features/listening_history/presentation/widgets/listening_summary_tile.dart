import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

class ListeningSummaryTile extends StatelessWidget {
  const ListeningSummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    this.deltaLabel,
    this.isPositiveDelta = true,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? deltaLabel;
  final bool isPositiveDelta;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: ThemeColors.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppSizing.size18, color: colorScheme.primary),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppSizing.font18,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppSizing.font12,
              color: ThemeColors.onSurfaceMuted(context),
            ),
          ),
          if (deltaLabel != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              deltaLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppSizing.font11,
                fontWeight: FontWeight.w600,
                color: isPositiveDelta
                    ? colorScheme.primary
                    : colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
