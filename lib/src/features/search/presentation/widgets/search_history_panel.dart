import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Displays recent search terms and forwards history/query actions.
class SearchHistoryPanel extends StatelessWidget {
  const SearchHistoryPanel({
    required this.history,
    required this.onClear,
    required this.onRemove,
    required this.onSelect,
    super.key,
  });

  final List<String> history;
  final VoidCallback onClear;
  final ValueChanged<String> onRemove;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  l10n.tr('recentSearches'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppSizing.font14,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              TextButton(onPressed: onClear, child: Text(l10n.tr('clear'))),
            ],
          ),
          const SizedBox(height: AppSpacing.xsSm),
          for (final term in history)
            ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 48,
              leading: const Icon(Icons.history_rounded),
              title: Text(term, maxLines: 2, overflow: TextOverflow.ellipsis),
              onTap: () => onSelect(term),
              trailing: IconButton(
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                tooltip: '${l10n.tr('remove')} · $term',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => onRemove(term),
              ),
            ),
        ],
      ),
    );
  }
}
