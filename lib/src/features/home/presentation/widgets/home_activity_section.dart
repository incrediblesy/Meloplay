import 'dart:math' show max;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';

/// Listening activity summary and period selector for the Home dashboard.
class HomeActivitySection extends StatelessWidget {
  const HomeActivitySection({
    super.key,
    required this.period,
    required this.summary,
    required this.series,
    required this.onPeriodChanged,
  });

  final ListeningStatsPeriod period;
  final ListeningStatsSummary summary;
  final List<DailyListeningEntry> series;
  final ValueChanged<ListeningStatsPeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final hasActivity =
        summary.plays > 0 || summary.listeningDuration > Duration.zero;
    final maxSec = series.fold<int>(0, (prev, e) => max(prev, e.seconds));
    final denom = maxSec > 0 ? maxSec : 1;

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
                  l10n.tr('listeningActivity'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppSizing.sectionTitle,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              PopupMenuButton<ListeningStatsPeriod>(
                initialValue: period,
                onSelected: (next) {
                  onPeriodChanged(next);
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: ListeningStatsPeriod.day,
                    child: Text(l10n.tr('periodToday')),
                  ),
                  PopupMenuItem(
                    value: ListeningStatsPeriod.week,
                    child: Text(l10n.tr('period7Days')),
                  ),
                  PopupMenuItem(
                    value: ListeningStatsPeriod.month,
                    child: Text(l10n.tr('period30Days')),
                  ),
                  PopupMenuItem(
                    value: ListeningStatsPeriod.allTime,
                    child: Text(l10n.tr('periodAllTime')),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.smLg,
                    vertical: AppSpacing.xsSm,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        switch (period) {
                          ListeningStatsPeriod.day => l10n.tr('periodToday'),
                          ListeningStatsPeriod.week => l10n.tr('period7Days'),
                          ListeningStatsPeriod.month => l10n.tr('period30Days'),
                          ListeningStatsPeriod.allTime => l10n.tr(
                            'periodAllTime',
                          ),
                        },
                        style: TextStyle(
                          fontSize: AppSizing.font12,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: AppSizing.size16,
                        color: colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smMd),
          if (!hasActivity)
            Text(
              l10n.tr('noListeningActivityYet'),
              style: TextStyle(
                fontSize: AppSizing.font13,
                color: ThemeColors.onSurfaceMuted(context),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatActivityDuration(
                          l10n,
                          summary.listeningDuration,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.hairline),
                      Text(
                        l10n.tr('listeningTime'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font11,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${summary.plays}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.hairline),
                      Text(
                        l10n.tr('totalPlays'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font11,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (series.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.smMd),
              SizedBox(
                height: AppSizing.size44,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final entry in series)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xxs,
                          ),
                          child: Container(
                            height: entry.seconds == 0
                                ? 4
                                : 6 +
                                      (entry.seconds / denom).clamp(0.0, 1.0) *
                                          34,
                            decoration: BoxDecoration(
                              color: entry.seconds == 0
                                  ? ThemeColors.dividerSubtle(context)
                                  : colorScheme.primary.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(AppRadius.xs),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.sm),
          Divider(
            height: AppSizing.strokeThin,
            color: ThemeColors.dividerSubtle(context),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () =>
                Navigator.of(context)
                    .pushNamed(AppRouter.listeningInsightsRoute),
            child: Padding(
              padding: const EdgeInsets.only(
                top: AppSpacing.smLg,
                bottom: AppSpacing.xxs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.tr('viewInsights'),
                      style: TextStyle(
                        fontSize: AppSizing.font13,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: AppSizing.size18,
                    color: colorScheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatActivityDuration(AppLocalizations l10n, Duration d) {
  final hours = d.inHours;
  final mins = d.inMinutes % 60;
  if (hours > 0) {
    return '$hours ${l10n.tr('unitHr')} $mins ${l10n.tr('unitMin')}';
  }
  if (mins > 0) {
    return '$mins ${l10n.tr('unitMin')}';
  }
  return '${d.inSeconds} ${l10n.tr('unitSec')}';
}
