import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

import 'package:meloplay/src/shared/presentation/config/library_tabs_config.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';

/// Interactive bottom sheet to reorder and show/hide Library tabs.
Future<void> showCustomizeLibraryTabsSheet(
  BuildContext context, {
  VoidCallback? onChanged,
}) {
  final l10n = AppLocalizations.of(context);
  final storage = AppScope.maybe<AppPreferences>(context);

  final rawOrder = storage?.get<List<dynamic>>(PreferenceKey.libraryTabsOrder);
  final rawHidden = storage?.get<List<dynamic>>(
    PreferenceKey.libraryHiddenTabs,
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
    final orderSnapshot = List<String>.from(order);
    final hiddenSnapshot = List<String>.from(hidden);
    try {
      if (storage != null) {
        await storage.set(PreferenceKey.libraryTabsOrder, orderSnapshot);
        await storage.set(PreferenceKey.libraryHiddenTabs, hiddenSnapshot);
      }
      onChanged?.call();
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'CustomizeLibraryTabs',
        ),
      );
    }
  }

  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('libraryTabsCustomize'),
    scrollContent: false,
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
                      margin: const EdgeInsets.only(bottom: AppSpacing.xsSm),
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
                                horizontal: AppSpacing.smMd,
                                vertical: AppSpacing.smMd,
                              ),
                              child: Icon(
                                Icons.drag_handle_rounded,
                                size: AppSizing.size20,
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
                                fontSize: AppSizing.font14,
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
                              size: AppSizing.size20,
                            ),
                            tooltip: l10n.tr('moveUp'),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: AppSizing.size48,
                              height: AppSizing.size48,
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
                              size: AppSizing.size20,
                            ),
                            tooltip: l10n.tr('moveDown'),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: AppSizing.size48,
                              height: AppSizing.size48,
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
                          const SizedBox(width: AppSpacing.xsSm),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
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
                  icon: const Icon(
                    Icons.restart_alt_rounded,
                    size: AppSizing.size18,
                  ),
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
