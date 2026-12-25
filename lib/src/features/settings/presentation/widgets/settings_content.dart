import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/developer_card.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_group.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

typedef SettingsGroupData = ({String title, List<SettingsRow> rows});

/// Searchable settings list, separated from the page's action coordination.
class SettingsContent extends StatefulWidget {
  const SettingsContent({
    required this.groups,
    required this.embedded,
    required this.onFollowDeveloper,
    required this.onStarRepository,
    super.key,
  });

  final List<SettingsGroupData> groups;
  final bool embedded;
  final VoidCallback onFollowDeveloper;
  final VoidCallback onStarRepository;

  @override
  State<SettingsContent> createState() => _SettingsContentState();
}

class _SettingsContentState extends State<SettingsContent> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() => _searchQuery = '');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final query = _searchQuery.trim().toLowerCase();

    bool matches(String groupTitle, SettingsRow row) {
      if (query.isEmpty) return true;
      return groupTitle.toLowerCase().contains(query) ||
          row.title.toLowerCase().contains(query) ||
          (row.subtitle?.toLowerCase().contains(query) ?? false) ||
          (row.value?.toLowerCase().contains(query) ?? false) ||
          row.searchKeywords.any(
            (keyword) => keyword.toLowerCase().contains(query),
          );
    }

    final filteredGroups = [
      for (final group in widget.groups)
        (
          title: group.title,
          rows: group.rows.where((row) => matches(group.title, row)).toList(),
        ),
    ].where((group) => group.rows.isNotEmpty).toList();

    final list = ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.viewTop,
        AppSpacing.md,
        AppSpacing.lgXl,
      ),
      children: [
        if (widget.embedded) ...[
          Text(
            l10n.tr('settings'),
            style: TextStyle(
              fontSize: AppSizing.font22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.smLg),
        ],
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: l10n.tr('searchSettingsHint'),
            prefixIcon: const Icon(
              Icons.search_rounded,
              size: AppSizing.size20,
            ),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      size: AppSizing.size18,
                    ),
                    tooltip: l10n.tr('clear'),
                    onPressed: _clearSearch,
                  )
                : null,
            isDense: true,
            filled: true,
            fillColor: ThemeColors.surfaceSubtle(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.mdSm),
        for (var index = 0; index < filteredGroups.length; index++) ...[
          if (index > 0) const SizedBox(height: AppSpacing.mdLg),
          SettingsGroup(
            title: filteredGroups[index].title,
            children: filteredGroups[index].rows,
          ),
        ],
        if (filteredGroups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
            child: Column(
              children: [
                Text(
                  l10n.tr('noMatchingSettings'),
                  style: TextStyle(
                    fontSize: AppSizing.font13,
                    color: ThemeColors.onSurfaceMuted(context),
                  ),
                ),
                const SizedBox(height: AppSpacing.smLg),
                TextButton(
                  onPressed: _clearSearch,
                  child: Text(l10n.tr('clearSearch')),
                ),
              ],
            ),
          ),
        if (query.isEmpty) ...[
          const SizedBox(height: AppSpacing.mdLg),
          DeveloperCard(
            name: 'Shokh',
            subtitle: 'Software Engineer',
            followLabel: l10n.tr('follow'),
            starLabel: l10n.tr('starRepo'),
            onFollow: widget.onFollowDeveloper,
            onStarRepo: widget.onStarRepository,
          ),
        ],
      ],
    );

    if (widget.embedded) return list;
    return ThemedScaffold(title: l10n.tr('settings'), body: list);
  }
}
