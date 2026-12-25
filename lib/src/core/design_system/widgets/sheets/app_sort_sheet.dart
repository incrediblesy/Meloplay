import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/app_segmented_button.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sheet_actions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';

/// One selectable sort option shown in the shared sort sheet.
class AppSortOption<T> {
  const AppSortOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final T value;
  final String label;
  final IconData icon;
}

/// Result of the shared sort sheet. Always null when dismissed/cancelled.
class AppSortResult<T> {
  const AppSortResult({required this.value, this.order = 0});

  final T value;
  final int order;
}

/// Shared Material 3 sort sheet used by songs and all collection views.
///
/// Selecting an option updates local state; [AppSheetActions] applies or
/// cancels consistently across every sort surface in the app.
Future<AppSortResult<T>?> showAppSortSheet<T>({
  required BuildContext context,
  required String title,
  required T current,
  required List<AppSortOption<T>> options,
  bool showOrder = false,
  int currentOrder = 0,
  String? orderLabel,
  String? ascendingLabel,
  String? descendingLabel,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<AppSortResult<T>>(
    context: context,
    title: title,
    contentPadding: const EdgeInsets.fromLTRB(
      AppSpacing.sm,
      AppSpacing.xs,
      AppSpacing.sm,
      AppSpacing.smMd,
    ),
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;
      var selected = current;
      var order = currentOrder;
      return StatefulBuilder(
        builder: (context, setModalState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final option in options)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                child: Material(
                  color: option.value == selected
                      ? colorScheme.primary.withValues(alpha: 0.12)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    dense: true,
                    minTileHeight: AppSizing.touchTarget,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    leading: Icon(
                      option.icon,
                      size: AppSizing.size20,
                      color: option.value == selected
                          ? colorScheme.primary
                          : Theme.of(context).colorScheme.onSurface
                                .withValues(alpha: 0.7),
                    ),
                    title: Text(
                      option.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppSizing.font14,
                        fontWeight: option.value == selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: option.value == selected
                            ? colorScheme.primary
                            : colorScheme.onSurface,
                      ),
                    ),
                    trailing: option.value == selected
                        ? Icon(
                            Icons.check_rounded,
                            size: AppSizing.size20,
                            color: colorScheme.primary,
                          )
                        : null,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setModalState(() => selected = option.value);
                    },
                  ),
                ),
              ),
            if (showOrder) ...[
              const SizedBox(height: AppSpacing.sm),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Text(
                  orderLabel ?? l10n.tr('order'),
                  style: TextStyle(
                    fontSize: AppSizing.font12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              SegmentedButton<int>(
                showSelectedIcon: false,
                style: appSegmentedButtonStyle(context),
                segments: [
                  ButtonSegment<int>(
                    value: 0,
                    label: Text(ascendingLabel ?? l10n.tr('ascending')),
                    icon: const Icon(
                      Icons.arrow_upward_rounded,
                      size: AppSizing.size18,
                    ),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    label: Text(descendingLabel ?? l10n.tr('descending')),
                    icon: const Icon(
                      Icons.arrow_downward_rounded,
                      size: AppSizing.size18,
                    ),
                  ),
                ],
                selected: {order},
                onSelectionChanged: (selection) {
                  setModalState(() => order = selection.first);
                },
              ),
            ],
            const SizedBox(height: AppSpacing.lgSm),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              child: AppSheetActions(
                stacked: false,
                primaryFlex: 2,
                secondaryLabel: l10n.tr('cancel'),
                onSecondary: () => Navigator.of(context).pop(),
                primaryLabel: l10n.tr('apply'),
                onPrimary: () =>
                    Navigator.of(context)
                        .pop(AppSortResult<T>(value: selected, order: order)),
              ),
            ),
          ],
        ),
      );
    },
  );
}
