import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';

/// Compact tappable pill displaying the active sort mode (and optional direction icon).
class SortPillButton extends StatelessWidget {
  const SortPillButton({
    super.key,
    required this.onTap,
    this.label,
    this.icon = Icons.swap_vert_rounded,
    this.maxLabelWidth = 132,
    this.tooltip,
  });

  final VoidCallback onTap;
  final String? label;
  final IconData icon;
  final double maxLabelWidth;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip ?? label ?? AppLocalizations.of(context).tr('sort'),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            widthFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.48,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 15, color: colorScheme.primary),
                    if (label != null &&
                        label!.isNotEmpty &&
                        maxLabelWidth > 0) ...[
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxLabelWidth),
                        child: Text(
                          label!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.85,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact summary + active sort pill + optional Grid/List toggle header row
/// reused across Albums, Artists, Genres, and Folders views.
class LibrarySectionBar extends StatelessWidget {
  const LibrarySectionBar({
    super.key,
    required this.summary,
    this.sortLabel,
    this.onSort,
    this.sortTooltip,
    this.isGridView,
    this.onToggleView,
  });

  final String summary;
  final String? sortLabel;
  final VoidCallback? onSort;
  final String? sortTooltip;
  final bool? isGridView;
  final VoidCallback? onToggleView;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface.withValues(alpha: 0.72),
              ),
            ),
          ),
          if (onSort != null)
            SortPillButton(
              label: sortLabel,
              onTap: onSort!,
              tooltip: sortTooltip ?? l10n.tr('sort'),
            ),
          if (onToggleView != null && isGridView != null) ...[
            const SizedBox(width: 4),
            IconButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                onToggleView!();
              },
              icon: Icon(
                isGridView! ? Icons.view_list_rounded : Icons.grid_view_rounded,
                size: 20,
                color: colorScheme.onSurface.withValues(alpha: 0.78),
              ),
              tooltip: l10n.tr(isGridView! ? 'listView' : 'gridView'),
              padding: const EdgeInsets.all(12),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            ),
          ],
        ],
      ),
    );
  }
}

/// Option descriptor for [showCollectionSortSheet].
class CollectionSortOption<T> {
  const CollectionSortOption({
    required this.value,
    required this.label,
    required this.icon,
  });

  final T value;
  final String label;
  final IconData icon;
}

/// Shared Material 3 bottom sheet for sorting collection views (Albums,
/// Artists, Genres, Folders).
Future<void> showCollectionSortSheet<T>({
  required BuildContext context,
  required String title,
  required T current,
  required List<CollectionSortOption<T>> options,
  required ValueChanged<T> onSelected,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  return showAppBottomSheet<void>(
    context: context,
    title: title,
    contentPadding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      children: options.map((opt) {
        final isSelected = opt.value == current;
        return ListTile(
          dense: true,
          visualDensity: const VisualDensity(vertical: -1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          tileColor: isSelected
              ? colorScheme.primary.withValues(alpha: 0.12)
              : null,
          leading: Icon(
            opt.icon,
            size: 20,
            color: isSelected
                ? colorScheme.primary
                : colorScheme.onSurface.withValues(alpha: 0.7),
          ),
          title: Text(
            opt.label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? colorScheme.primary : colorScheme.onSurface,
            ),
          ),
          trailing: isSelected
              ? Icon(Icons.check_rounded, size: 19, color: colorScheme.primary)
              : null,
          onTap: () {
            Navigator.of(sheetContext).pop();
            if (!isSelected) {
              onSelected(opt.value);
            }
          },
        );
      }).toList(),
    ),
  );
}
