import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/library/presentation/folders/folders_view.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

class ExcludedFoldersSection extends StatefulWidget {
  const ExcludedFoldersSection({
    super.key,
    required this.folders,
    required this.excludedFolders,
    required this.isLoading,
    required this.onToggle,
  });

  final List<FolderGroup> folders;
  final Set<String> excludedFolders;
  final bool isLoading;
  final ValueChanged<String> onToggle;

  @override
  State<ExcludedFoldersSection> createState() => ExcludedFoldersSectionState();
}

class ExcludedFoldersSectionState extends State<ExcludedFoldersSection> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static String _formatFolderPath(String rawPath, AppLocalizations l10n) {
    final normalized = rawPath.replaceAll('\\', '/');
    final stripped = normalized.replaceFirst(
      RegExp(r'^/storage/(?:emulated/\d+|[^/]+)/?'),
      '',
    );
    return stripped.isEmpty ? l10n.tr('internalStorage') : stripped;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final folders = widget.folders;
    final excludedFolders = widget.excludedFolders;
    final isLoading = widget.isLoading;
    final visibleFolders = _query.isEmpty
        ? folders
        : folders
              .where(
                (f) =>
                    f.name.toLowerCase().contains(_query) ||
                    f.path.toLowerCase().contains(_query),
              )
              .toList();

    return Material(
      color: ThemeColors.surfaceSubtle(context),
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.tr('excludedFolders'),
                    style: TextStyle(
                      fontSize: AppSizing.font16,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                if (excludedFolders.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xxs,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.error.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(AppRadius.artwork),
                    ),
                    child: Text(
                      '${excludedFolders.length}',
                      style: TextStyle(
                        fontSize: AppSizing.font12,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.tr('excludedFoldersSub'),
              style: TextStyle(
                fontSize: AppSizing.font13,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: AppSpacing.smMd),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.smMd),
                child: Center(
                  child: SizedBox(
                    width: AppSizing.size22,
                    height: AppSizing.size22,
                    child: AppInlineSpinner(),
                  ),
                ),
              )
            else if (folders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Text(
                  l10n.tr('noFoldersFound'),
                  style: TextStyle(
                    fontSize: AppSizing.font13,
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              )
            else ...[
              if (folders.length > 6) ...[
                TextField(
                  controller: _searchController,
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: l10n.tr('searchFoldersHint'),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: AppSizing.size18,
                    ),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              Column(
                children: visibleFolders.map((folder) {
                  final isExcluded = excludedFolders.contains(folder.path);
                  final countLabel =
                      '${folder.songs.length} ${l10n.tr(folder.songs.length == 1 ? 'songSingular' : 'songPlural')}';
                  return SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      folder.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppSizing.font14,
                        fontWeight: FontWeight.w600,
                        color: isExcluded
                            ? colorScheme.onSurface.withValues(alpha: 0.5)
                            : colorScheme.onSurface,
                        decoration: isExcluded
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                    ),
                    subtitle: Text(
                      '$countLabel • ${_formatFolderPath(folder.path, l10n)}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppSizing.font12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    activeTrackColor: colorScheme.error,
                    value: isExcluded,
                    onChanged: (_) => widget.onToggle(folder.path),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ScanFilterSection extends StatelessWidget {
  const ScanFilterSection({
    super.key,
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selectedValue,
    required this.onSelected,
    this.customLabel,
    this.onCustomTap,
  });

  final String title;
  final String subtitle;
  final Map<int, String> options;
  final int selectedValue;
  final ValueChanged<int> onSelected;
  final String? customLabel;
  final VoidCallback? onCustomTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isCustomSelected = !options.containsKey(selectedValue);

    return Material(
      color: ThemeColors.surfaceSubtle(context),
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: AppSizing.font16,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: AppSizing.font13,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: AppSpacing.mdSm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                ...options.entries.map((entry) {
                  final selected = entry.key == selectedValue;
                  return ChoiceChip(
                    label: Text(entry.value),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: colorScheme.primary,
                    backgroundColor: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    onSelected: (_) => onSelected(entry.key),
                  );
                }),
                if (customLabel != null && onCustomTap != null)
                  ChoiceChip(
                    avatar: Icon(
                      Icons.tune_rounded,
                      size: AppSizing.size16,
                      color: isCustomSelected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    label: Text(customLabel!),
                    selected: isCustomSelected,
                    showCheckmark: false,
                    selectedColor: colorScheme.primary,
                    backgroundColor: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isCustomSelected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    onSelected: (_) => onCustomTap!(),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
