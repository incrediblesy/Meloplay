import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';

/// Compact selectable daily listening chart used by Listening Insights.
class DailyListeningBarChart extends StatelessWidget {
  const DailyListeningBarChart({
    required this.series,
    required this.selectedIndex,
    required this.onSelectBar,
    super.key,
  });

  final List<DailyListeningEntry> series;
  final int? selectedIndex;
  final ValueChanged<int> onSelectBar;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final maxSeconds = series.fold<int>(
      0,
      (prev, entry) => math.max(prev, entry.seconds),
    );
    final denominator = maxSeconds > 0 ? maxSeconds : 1;

    return SizedBox(
      height: AppSizing.size120,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isShortRange = series.length <= 7;
          const dailySlotWidth = 48.0;
          final slotWidth = isShortRange
              ? math.max(constraints.maxWidth / series.length, dailySlotWidth)
              : dailySlotWidth;
          final chartWidth = isShortRange
              ? slotWidth * series.length
              : math.max(constraints.maxWidth, series.length * dailySlotWidth);
          final bars = List<Widget>.generate(series.length, (index) {
            final entry = series[index];
            final fraction = (entry.seconds / denominator).clamp(0.0, 1.0);
            final isSelected = selectedIndex == index;
            final barColor = entry.seconds == 0
                ? ThemeColors.dividerSubtle(context)
                : (isSelected
                      ? colorScheme.primary
                      : colorScheme.primary.withValues(alpha: 0.72));
            final barHeight = entry.seconds == 0
                ? 4.0
                : (8.0 + fraction * 68.0);
            final showLabel =
                isShortRange ||
                index == 0 ||
                index == series.length - 1 ||
                entry.date.day == 1;
            final slot = SizedBox(
              width: slotWidth,
              child: Semantics(
                button: true,
                selected: isSelected,
                label: l10n.tr('insightsChartPoint', {
                  'date': MaterialLocalizations.of(context)
                      .formatMediumDate(entry.date),
                  'minutes': entry.seconds ~/ 60,
                  'plays': entry.plays,
                }),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onSelectBar(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: isShortRange ? 18 : 14,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xsSm),
                      SizedBox(
                        height: AppSizing.size16,
                        child: Text(
                          showLabel ? '${entry.date.day}' : '',
                          maxLines: 1,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: AppSizing.font10,
                            color: ThemeColors.onSurfaceMuted(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
            return isShortRange ? Expanded(child: slot) : slot;
          });
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: chartWidth,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: bars,
              ),
            ),
          );
        },
      ),
    );
  }
}
