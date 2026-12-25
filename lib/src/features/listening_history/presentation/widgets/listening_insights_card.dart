import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

class ListeningInsightsCard extends StatelessWidget {
  const ListeningInsightsCard({
    super.key,
    required this.totalPlays,
    required this.duration,
    this.estimatedTrackTime = false,
    this.topArtist,
    this.topAlbum,
    this.periodSummary,
    this.selectedPeriod = ListeningStatsPeriod.week,
    this.onPeriodChanged,
  });

  final int totalPlays;
  final Duration duration;
  final bool estimatedTrackTime;
  final String? topArtist;
  final String? topAlbum;
  final ListeningStatsSummary? periodSummary;
  final ListeningStatsPeriod selectedPeriod;
  final ValueChanged<ListeningStatsPeriod>? onPeriodChanged;

  String _formatPeriodDuration(AppLocalizations l10n, Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes % 60;
    if (hours > 0) {
      return '$hours ${l10n.tr('unitHr')} $mins ${l10n.tr('unitMin')}';
    }
    if (mins > 0) return '$mins ${l10n.tr('unitMin')}';
    return '${d.inSeconds} ${l10n.tr('unitSec')}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final unknownLabel = l10n.tr('unknown');

    return DecoratedBox(
      decoration: BoxDecoration(
        color: ThemeColors.cardSurface(context),
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppRadius.card),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _InsightMetric(
                  icon: Icons.play_circle_outline_rounded,
                  label: l10n.tr('totalPlays'),
                  value: '$totalPlays',
                ),
                const SizedBox(width: AppSpacing.smMd),
                _InsightMetric(
                  icon: Icons.schedule_rounded,
                  label: l10n.tr(
                    estimatedTrackTime ? 'estimatedTrackTime' : 'listeningTime',
                  ),
                  value: _formatPeriodDuration(l10n, duration),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.smMd),
            Divider(
              height: AppSizing.strokeThin,
              color: colorScheme.outlineVariant.withValues(
                alpha: isDark ? 0.16 : 0.3,
              ),
            ),
            const SizedBox(height: AppSpacing.smLg),
            _InsightRow(
              icon: Icons.person_outline_rounded,
              label: l10n.tr('topArtist'),
              value: l10n.mediaLabel(topArtist, fallback: unknownLabel),
            ),
            const SizedBox(height: AppSpacing.sm),
            _InsightRow(
              icon: Icons.album_outlined,
              label: l10n.tr('topAlbum'),
              value: l10n.mediaLabel(topAlbum, fallback: unknownLabel),
            ),
            if (periodSummary != null && onPeriodChanged != null) ...[
              const SizedBox(height: AppSpacing.smMd),
              Divider(
                height: AppSizing.strokeThin,
                color: colorScheme.outlineVariant.withValues(
                  alpha: isDark ? 0.16 : 0.3,
                ),
              ),
              const SizedBox(height: AppSpacing.smLg),
              Row(
                children: [
                  Icon(
                    Icons.bar_chart_rounded,
                    size: AppSizing.size16,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: AppSpacing.xsSm),
                  Expanded(
                    child: Text(
                      l10n.tr('listeningActivity'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppSizing.font12,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface.withValues(alpha: 0.62),
                      ),
                    ),
                  ),
                  Text(
                    '${_formatPeriodDuration(l10n, periodSummary!.listeningDuration)} • ${periodSummary!.plays}×',
                    style: TextStyle(
                      fontSize: AppSizing.font13,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  for (final period in ListeningStatsPeriod.values)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: period == ListeningStatsPeriod.values.last
                              ? 0
                              : AppSpacing.xs,
                        ),
                        child: ChoiceChip(
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: SizedBox(
                            width: double.infinity,
                            child: Text(
                              l10n.tr(switch (period) {
                                ListeningStatsPeriod.day => 'periodToday',
                                ListeningStatsPeriod.week => 'periodWeek',
                                ListeningStatsPeriod.month => 'periodMonth',
                                ListeningStatsPeriod.allTime => 'periodAllTime',
                              }),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: AppSizing.font12,
                              ),
                            ),
                          ),
                          selected: selectedPeriod == period,
                          onSelected: (_) => onPeriodChanged!(period),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: AppSizing.size16, color: colorScheme.primary),
        const SizedBox(width: AppSpacing.xsSm),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: AppSizing.font12,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: MarqueeText(
            value,
            style: TextStyle(
              fontSize: AppSizing.font13,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _InsightMetric extends StatelessWidget {
  const _InsightMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: AppSizing.size15, color: colorScheme.primary),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppSizing.font11,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppSizing.font16,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
