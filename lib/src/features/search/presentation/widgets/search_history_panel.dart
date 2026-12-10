import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';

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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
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
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              TextButton(onPressed: onClear, child: Text(l10n.tr('clear'))),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: history
                .map(
                  (term) => InputChip(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    avatar: const Icon(Icons.history_rounded, size: 15),
                    label: Text(term, style: const TextStyle(fontSize: 13)),
                    deleteIcon: const Icon(Icons.close_rounded, size: 15),
                    onDeleted: () => onRemove(term),
                    onPressed: () => onSelect(term),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}
