import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/layout/app_segmented_button.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';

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
    final songs = context.read<HomeBloc>().state.songs;
    if (songs.isEmpty) return 0;
    final repo = sl.isRegistered<SongRepository>()
        ? sl<SongRepository>()
        : null;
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

  String _fieldLabel(AppLocalizations l10n, SmartRuleField field) {
    return switch (field) {
      SmartRuleField.title => l10n.tr('ruleFieldTitle'),
      SmartRuleField.artist => l10n.tr('ruleFieldArtist'),
      SmartRuleField.album => l10n.tr('ruleFieldAlbum'),
      SmartRuleField.genre => l10n.tr('ruleFieldGenre'),
      SmartRuleField.folder => l10n.tr('ruleFieldFolder'),
      SmartRuleField.isFavorite => l10n.tr('ruleFieldFavorite'),
      SmartRuleField.playCount => l10n.tr('ruleFieldPlayCount'),
      SmartRuleField.durationMs => l10n.tr('ruleFieldDurationSec'),
      SmartRuleField.dateAddedDays => l10n.tr('ruleFieldAddedDays'),
    };
  }

  String _operatorLabel(AppLocalizations l10n, SmartRuleOperator op) {
    return switch (op) {
      SmartRuleOperator.contains => l10n.tr('ruleOpContains'),
      SmartRuleOperator.equals => l10n.tr('ruleOpEquals'),
      SmartRuleOperator.greaterThan => l10n.tr('ruleOpGreaterThan'),
      SmartRuleOperator.lessThan => l10n.tr('ruleOpLessThan'),
      SmartRuleOperator.withinDays => l10n.tr('ruleOpWithinDays'),
      SmartRuleOperator.isTrue => l10n.tr('yes'),
      SmartRuleOperator.isFalse => l10n.tr('no'),
    };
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

  List<SmartRuleOperator> _operatorsFor(SmartRuleField field) {
    return switch (field) {
      SmartRuleField.isFavorite => const [
        SmartRuleOperator.isTrue,
        SmartRuleOperator.isFalse,
      ],
      SmartRuleField.playCount || SmartRuleField.durationMs => const [
        SmartRuleOperator.greaterThan,
        SmartRuleOperator.lessThan,
        SmartRuleOperator.equals,
      ],
      SmartRuleField.dateAddedDays => const [SmartRuleOperator.withinDays],
      _ => const [SmartRuleOperator.contains, SmartRuleOperator.equals],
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
          width: 1.4,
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
            _buildRuleCard(context, l10n, i),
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
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(l10n.tr('addRule')),
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: ThemeColors.surfaceSubtle(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Icon(Icons.sort_rounded, size: 18, color: colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.tr('smartSortBy'),
                    style: TextStyle(
                      fontSize: 13.5,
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
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _sortLabel(l10n, _sortBy),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.tr('smartMatchingSongs', {'count': previewMatches}),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: canSave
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
            child: Text(l10n.tr('saveSmartPlaylist')),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleCard(
    BuildContext context,
    AppLocalizations l10n,
    int index,
  ) {
    final rule = _rules[index];
    final colorScheme = Theme.of(context).colorScheme;
    final allowedOps = _operatorsFor(rule.field);
    final currentOp = allowedOps.contains(rule.operator)
        ? rule.operator
        : allowedOps.first;
    final isNumeric =
        rule.field == SmartRuleField.playCount ||
        rule.field == SmartRuleField.durationMs ||
        rule.field == SmartRuleField.dateAddedDays;

    // Display duration in seconds for human readability while storing ms.
    final displayValue = rule.field == SmartRuleField.durationMs
        ? ((int.tryParse(rule.value) ?? 0) > 0
              ? ((int.tryParse(rule.value) ?? 0) ~/ 1000).toString()
              : '')
        : rule.value;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.smMd),
        decoration: BoxDecoration(
          color: ThemeColors.surfaceSubtle(context),
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: PopupMenuButton<SmartRuleField>(
                    initialValue: rule.field,
                    onSelected: (next) {
                      final ops = _operatorsFor(next);
                      setState(() {
                        _rules[index] = SmartPlaylistRule(
                          field: next,
                          operator: ops.first,
                          value: '',
                        );
                      });
                    },
                    itemBuilder: (_) => [
                      for (final f in SmartRuleField.values)
                        PopupMenuItem(
                          value: f,
                          child: Text(_fieldLabel(l10n, f)),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.surface.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _fieldLabel(l10n, rule.field),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: ThemeColors.onSurfaceMuted(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: PopupMenuButton<SmartRuleOperator>(
                    initialValue: currentOp,
                    onSelected: (nextOp) {
                      setState(() {
                        _rules[index] = SmartPlaylistRule(
                          field: rule.field,
                          operator: nextOp,
                          value: rule.value,
                        );
                      });
                    },
                    itemBuilder: (_) => [
                      for (final op in allowedOps)
                        PopupMenuItem(
                          value: op,
                          child: Text(_operatorLabel(l10n, op)),
                        ),
                    ],
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _operatorLabel(l10n, currentOp),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 16,
                            color: colorScheme.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_rules.length > 1) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    onPressed: () => setState(() => _rules.removeAt(index)),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: ThemeColors.onSurfaceMuted(context),
                    ),
                    tooltip: l10n.tr('delete'),
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                  ),
                ],
              ],
            ),
            if (rule.field != SmartRuleField.isFavorite) ...[
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: ValueKey('rule_${index}_${rule.field.name}'),
                initialValue: displayValue,
                keyboardType: isNumeric
                    ? TextInputType.number
                    : TextInputType.text,
                decoration: InputDecoration(
                  isDense: true,
                  filled: true,
                  fillColor: colorScheme.surface.withValues(alpha: 0.55),
                  hintText: isNumeric
                      ? l10n.tr('ruleValueHintNumber')
                      : l10n.tr('ruleValueHintText'),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (val) {
                  final stored = rule.field == SmartRuleField.durationMs
                      ? ((int.tryParse(val.trim()) ?? 0) * 1000).toString()
                      : val;
                  _rules[index] = SmartPlaylistRule(
                    field: rule.field,
                    operator: currentOp,
                    value: stored,
                  );
                  setState(() {});
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
