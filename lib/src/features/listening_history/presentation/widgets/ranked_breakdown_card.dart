import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

class RankedBreakdownCard extends StatelessWidget {
  const RankedBreakdownCard({
    required this.title,
    required this.badge,
    required this.items,
    super.key,
  });

  final String title;
  final String badge;
  final List<({String label, String subtitle, int plays, VoidCallback? onTap})>
  items;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final maxPlays = items.fold<int>(1, (m, e) => math.max(m, e.plays));

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: ThemeColors.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppSizing.sectionTitle,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.tiny,
                ),
                decoration: BoxDecoration(
                  color: ThemeColors.surfaceRaised(context),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: AppSizing.font11,
                    fontWeight: FontWeight.w600,
                    color: ThemeColors.onSurfaceMuted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.xs),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: items[i].onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xsSm,
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: AppSizing.size22,
                          child: Text(
                            '${i + 1}.',
                            style: TextStyle(
                              fontSize: AppSizing.font12,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                              color: ThemeColors.onSurfaceMuted(context),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                items[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppSizing.font13,
                                  fontWeight: FontWeight.w600,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              if (items[i].subtitle.isNotEmpty)
                                Text(
                                  items[i].subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppSizing.font11,
                                    color: ThemeColors.onSurfaceMuted(context),
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.xs),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.progress,
                                ),
                                child: LinearProgressIndicator(
                                  value: (items[i].plays / maxPlays).clamp(
                                    0.0,
                                    1.0,
                                  ),
                                  minHeight: 4,
                                  backgroundColor: ThemeColors.dividerSubtle(
                                    context,
                                  ),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    colorScheme.primary.withValues(alpha: 0.8),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.smLg),
                        Text(
                          '${items[i].plays}×',
                          style: TextStyle(
                            fontSize: AppSizing.font12,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: colorScheme.primary,
                          ),
                        ),
                        if (items[i].onTap != null) ...[
                          const SizedBox(width: AppSpacing.xxs),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: AppSizing.size18,
                            color: ThemeColors.onSurfaceMuted(context),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
