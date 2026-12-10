import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

/// Canonical Library sub-tab IDs in default order.
const List<String> defaultLibraryTabOrder = [
  'songs',
  'albums',
  'artists',
  'genres',
  'folders',
];

String libraryTabLabel(AppLocalizations l10n, String id) {
  return switch (id) {
    'songs' => l10n.tr('songs'),
    'albums' => l10n.tr('albums'),
    'artists' => l10n.tr('artists'),
    'genres' => l10n.tr('genres'),
    'folders' => l10n.tr('folders'),
    _ => id,
  };
}

/// Resolves the ordered list of currently visible Library tab IDs from storage,
/// always guaranteeing at least one visible tab.
List<String> resolveVisibleLibraryTabs(AppStorage? storage) {
  if (storage == null) return defaultLibraryTabOrder;
  final rawOrder = storage.getNullable<List<dynamic>>(
    HiveBox.libraryTabsOrderKey,
  );
  final rawHidden = storage.getNullable<List<dynamic>>(
    HiveBox.libraryHiddenTabsKey,
  );
  final hidden = rawHidden != null
      ? rawHidden.map((e) => e.toString()).toSet()
      : <String>{};

  final valid = defaultLibraryTabOrder.toSet();
  final ordered = <String>[];
  if (rawOrder != null) {
    for (final item in rawOrder) {
      final id = item.toString();
      if (valid.contains(id) && !ordered.contains(id)) {
        ordered.add(id);
      }
    }
  }
  for (final fallback in defaultLibraryTabOrder) {
    if (!ordered.contains(fallback)) ordered.add(fallback);
  }
  final visible = ordered.where((id) => !hidden.contains(id)).toList();
  return visible.isNotEmpty ? visible : defaultLibraryTabOrder;
}

/// Interactive bottom sheet to reorder and show/hide Library tabs.
Future<void> showCustomizeLibraryTabsSheet(
  BuildContext context, {
  VoidCallback? onChanged,
}) {
  final l10n = AppLocalizations.of(context);
  final storage = sl.isRegistered<AppStorage>() ? sl<AppStorage>() : null;

  final rawOrder = storage?.getNullable<List<dynamic>>(
    HiveBox.libraryTabsOrderKey,
  );
  final rawHidden = storage?.getNullable<List<dynamic>>(
    HiveBox.libraryHiddenTabsKey,
  );
  final order = <String>[];
  if (rawOrder != null) {
    for (final item in rawOrder) {
      final id = item.toString();
      if (defaultLibraryTabOrder.contains(id) && !order.contains(id)) {
        order.add(id);
      }
    }
  }
  for (final fallback in defaultLibraryTabOrder) {
    if (!order.contains(fallback)) order.add(fallback);
  }
  final hidden = rawHidden != null
      ? rawHidden.map((e) => e.toString()).toSet()
      : <String>{};

  Future<void> persist() async {
    if (storage != null) {
      await storage.setValue(
        HiveBox.libraryTabsOrderKey,
        List<String>.from(order),
      );
      await storage.setValue(HiveBox.libraryHiddenTabsKey, hidden.toList());
    }
    onChanged?.call();
  }

  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('libraryTabsCustomize'),
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;
      return StatefulBuilder(
        builder: (context, setModalState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  itemCount: order.length,
                  onReorderItem: (oldIndex, newIndex) {
                    setModalState(() {
                      final moved = order.removeAt(oldIndex);
                      order.insert(newIndex, moved);
                    });
                    unawaited(persist());
                  },
                  itemBuilder: (context, index) {
                    final id = order[index];
                    final isVisible = !hidden.contains(id);
                    return Container(
                      key: ValueKey('library_tab_$id'),
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: ThemeColors.surfaceSubtle(context),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        children: [
                          ReorderableDragStartListener(
                            index: index,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              child: Icon(
                                Icons.drag_handle_rounded,
                                size: 20,
                                color: ThemeColors.onSurfaceMuted(context),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              libraryTabLabel(l10n, id),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isVisible
                                    ? colorScheme.onSurface
                                    : ThemeColors.onSurfaceMuted(context),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: index > 0
                                ? () {
                                    setModalState(() {
                                      final moved = order.removeAt(index);
                                      order.insert(index - 1, moved);
                                    });
                                    unawaited(persist());
                                  }
                                : null,
                            icon: const Icon(
                              Icons.keyboard_arrow_up_rounded,
                              size: 20,
                            ),
                            tooltip: l10n.tr('moveUp'),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
                            ),
                          ),
                          IconButton(
                            onPressed: index < order.length - 1
                                ? () {
                                    setModalState(() {
                                      final moved = order.removeAt(index);
                                      order.insert(index + 1, moved);
                                    });
                                    unawaited(persist());
                                  }
                                : null,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 20,
                            ),
                            tooltip: l10n.tr('moveDown'),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
                            ),
                          ),
                          Switch(
                            value: isVisible,
                            onChanged: (value) {
                              if (!value && hidden.length >= order.length - 1) {
                                return;
                              }
                              setModalState(() {
                                if (value) {
                                  hidden.remove(id);
                                } else {
                                  hidden.add(id);
                                }
                              });
                              unawaited(persist());
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    setModalState(() {
                      order
                        ..clear()
                        ..addAll(defaultLibraryTabOrder);
                      hidden.clear();
                    });
                    unawaited(persist());
                  },
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: Text(l10n.tr('resetToDefault')),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}
