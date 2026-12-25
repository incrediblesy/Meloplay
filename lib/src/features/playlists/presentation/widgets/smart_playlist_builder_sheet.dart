import 'package:meloplay/src/features/playlists/presentation/widgets/smart_playlist_rule_card.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/app_segmented_button.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/features/library/data/song_catalog.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sheet_actions.dart';

class SmartPlaylistResult {
  const SmartPlaylistResult({
    required this.name,
    required this.description,
    required this.definition,
  });

  final String name;
  final String description;
  final SmartPlaylistDefinition definition;
}

class SmartPlaylistBuilderSheet extends StatefulWidget {
  const SmartPlaylistBuilderSheet({
    super.key,
    this.initialName = '',
    this.initialDescription = '',
    this.initialDefinition,
  });

  final String initialName;
  final String initialDescription;
  final SmartPlaylistDefinition? initialDefinition;

  @override
  State<SmartPlaylistBuilderSheet> createState() =>
      _SmartPlaylistBuilderSheetState();
}

class _SmartPlaylistBuilderSheetState extends State<SmartPlaylistBuilderSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late SmartRuleMatchMode _matchMode;
  late SmartSortBy _sortBy;
  late List<SmartPlaylistRule> _rules;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _descController = TextEditingController(text: widget.initialDescription);
    final def = widget.initialDefinition;
    _matchMode = def?.matchMode ?? SmartRuleMatchMode.all;
    _sortBy = def?.sortBy ?? SmartSortBy.title;
    _rules = def != null && def.rules.isNotEmpty
        ? List<SmartPlaylistRule>.from(def.rules)
        : [
            const SmartPlaylistRule(
              field: SmartRuleField.isFavorite,
              operator: SmartRuleOperator.isTrue,
            ),
          ];
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  SmartPlaylistDefinition _buildDefinition() {
    return SmartPlaylistDefinition(
      matchMode: _matchMode,
      rules: _rules,
      sortBy: _sortBy,
    );
  }

  int _previewCount(BuildContext context) {
    final songs = context.read<LibraryBloc>().state.songs;
    if (songs.isEmpty) return 0;
    final repo = AppScope.maybe<SongCatalog>(context);
    final favs = <String>{};
    final counts = <String, int>{};
    if (repo != null) {
      for (final s in songs) {
        final id = s.id.toString();
        if (repo.isFavorite(id)) favs.add(id);
        final c = repo.getPlayCount(id);
        if (c > 0) counts[id] = c;
      }
    }
    return SmartPlaylistEvaluator.evaluate(
      _buildDefinition(),
      songs,
      favoriteIds: favs,
      playCounts: counts,
    ).length;
  }

  String _sortLabel(AppLocalizations l10n, SmartSortBy sort) {
    return switch (sort) {
      SmartSortBy.title => l10n.tr('ruleFieldTitle'),
      SmartSortBy.artist => l10n.tr('ruleFieldArtist'),
      SmartSortBy.playCountDesc => l10n.tr('mostPlayed'),
      SmartSortBy.durationDesc => l10n.tr('smartSortLongest'),
      SmartSortBy.dateAddedDesc => l10n.tr('recentlyAdded'),
    };
  }

  InputDecoration _inputDecoration(BuildContext context, String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: ThemeColors.surfaceSubtle(context),
      isDense: true,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.primary,
          width: AppSizing.strokeProminent,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final previewMatches = _previewCount(context);
    final canSave =
        _nameController.text.trim().isNotEmpty &&
        _buildDefinition().isValidDefinition;

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _nameController,
            onChanged: (_) => setState(() {}),
            decoration: _inputDecoration(context, l10n.tr('playlistName')),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _descController,
            decoration: _inputDecoration(
              context,
              l10n.tr('playlistDescriptionHint'),
            ),
          ),
          const SizedBox(height: AppSpacing.smMd),
          SegmentedButton<SmartRuleMatchMode>(
            showSelectedIcon: false,
            style: appSegmentedButtonStyle(context),
            segments: [
              ButtonSegment(
                value: SmartRuleMatchMode.all,
                label: Text(
                  l10n.tr('matchAllRules'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ButtonSegment(
                value: SmartRuleMatchMode.any,
                label: Text(
                  l10n.tr('matchAnyRule'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
            selected: {_matchMode},
            onSelectionChanged: (sel) => setState(() => _matchMode = sel.first),
          ),
          const SizedBox(height: AppSpacing.smMd),
          for (var i = 0; i < _rules.length; i++)
            SmartPlaylistRuleCard(
              key: ValueKey(i),
              rule: _rules[i],
              onChanged: (rule) => setState(() => _rules[i] = rule),
              onRemove: _rules.length > 1
                  ? () => setState(() => _rules.removeAt(i))
                  : null,
            ),
          if (_rules.length < SmartPlaylistDefinition.maxRules)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _rules.add(
                      const SmartPlaylistRule(
                        field: SmartRuleField.artist,
                        operator: SmartRuleOperator.contains,
                        value: '',
                      ),
                    );
                  });
                },
                icon: const Icon(Icons.add_rounded, size: AppSizing.size18),
                label: Text(l10n.tr('addRule')),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.smMd,
              vertical: AppSpacing.xsSm,
            ),
            decoration: BoxDecoration(
              color: ThemeColors.surfaceSubtle(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.sort_rounded,
                  size: AppSizing.size18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.smLg),
                Expanded(
                  child: Text(
                    l10n.tr('smartSortBy'),
                    style: TextStyle(
                      fontSize: AppSizing.font13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                PopupMenuButton<SmartSortBy>(
                  initialValue: _sortBy,
                  onSelected: (next) => setState(() => _sortBy = next),
                  itemBuilder: (_) => [
                    for (final s in SmartSortBy.values)
                      PopupMenuItem(value: s, child: Text(_sortLabel(l10n, s))),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xsSm,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _sortLabel(l10n, _sortBy),
                          style: TextStyle(
                            fontSize: AppSizing.font13,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: AppSizing.size18,
                          color: colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.smMd),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.smMd,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: AppSizing.size16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    l10n.tr('smartMatchingSongs', {'count': previewMatches}),
                    style: TextStyle(
                      fontSize: AppSizing.font13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppSheetActions(
            primaryLabel: l10n.tr('saveSmartPlaylist'),
            onPrimary: canSave
                ? () {
                    Navigator.of(context).pop(
                      SmartPlaylistResult(
                        name: _nameController.text.trim(),
                        description: _descController.text.trim(),
                        definition: _buildDefinition(),
                      ),
                    );
                  }
                : null,
          ),
        ],
      ),
    );
  }
}
