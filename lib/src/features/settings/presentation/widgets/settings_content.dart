import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/developer_card.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_group.dart';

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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (widget.embedded) ...[
          Text(
            l10n.tr('settings'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: l10n.tr('searchSettingsHint'),
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: l10n.tr('clear'),
                    onPressed: _clearSearch,
                  )
                : null,
            isDense: true,
            filled: true,
            fillColor: ThemeColors.surfaceSubtle(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (var index = 0; index < filteredGroups.length; index++) ...[
          if (index > 0) const SizedBox(height: 18),
          SettingsGroup(
            title: filteredGroups[index].title,
            children: filteredGroups[index].rows,
          ),
        ],
        if (filteredGroups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                Text(
                  l10n.tr('noMatchingSettings'),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: ThemeColors.onSurfaceMuted(context),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: _clearSearch,
                  child: Text(l10n.tr('clearSearch')),
                ),
              ],
            ),
          ),
        if (query.isEmpty) ...[
          const SizedBox(height: 18),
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
