import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';

class SmartPlaylistRuleCard extends StatelessWidget {
  const SmartPlaylistRuleCard({
    required this.rule,
    required this.onChanged,
    required this.onRemove,
    super.key,
  });

  final SmartPlaylistRule rule;
  final ValueChanged<SmartPlaylistRule> onChanged;
  final VoidCallback? onRemove;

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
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
    final fieldSelector = PopupMenuButton<SmartRuleField>(
      initialValue: rule.field,
      onSelected: (next) {
        final ops = _operatorsFor(next);
        onChanged(
          SmartPlaylistRule(field: next, operator: ops.first, value: ''),
        );
      },
      itemBuilder: (_) => [
        for (final field in SmartRuleField.values)
          PopupMenuItem(value: field, child: Text(_fieldLabel(l10n, field))),
      ],
      child: _RuleSelector(
        label: _fieldLabel(l10n, rule.field),
        foreground: colorScheme.onSurface,
        background: colorScheme.surface.withValues(alpha: 0.55),
      ),
    );
    final operatorSelector = PopupMenuButton<SmartRuleOperator>(
      initialValue: currentOp,
      onSelected: (nextOp) {
        onChanged(
          SmartPlaylistRule(
            field: rule.field,
            operator: nextOp,
            value: rule.value,
          ),
        );
      },
      itemBuilder: (_) => [
        for (final op in allowedOps)
          PopupMenuItem(value: op, child: Text(_operatorLabel(l10n, op))),
      ],
      child: _RuleSelector(
        label: _operatorLabel(l10n, currentOp),
        foreground: colorScheme.primary,
        background: colorScheme.primary.withValues(alpha: 0.12),
      ),
    );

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
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(13);
                final stackSelectors =
                    constraints.maxWidth < 440 || textScale > 16;
                final selectors = stackSelectors
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          fieldSelector,
                          const SizedBox(height: AppSpacing.sm),
                          operatorSelector,
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: fieldSelector),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(child: operatorSelector),
                        ],
                      );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: selectors),
                    if (onRemove != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      IconButton(
                        onPressed: onRemove,
                        icon: Icon(
                          Icons.close_rounded,
                          size: AppSizing.size18,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                        tooltip: l10n.tr('delete'),
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            if (rule.field != SmartRuleField.isFavorite) ...[
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: ValueKey('rule_${rule.field.name}'),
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
                    borderRadius: BorderRadius.circular(AppRadius.artwork),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: (val) {
                  final stored = rule.field == SmartRuleField.durationMs
                      ? ((int.tryParse(val.trim()) ?? 0) * 1000).toString()
                      : val;
                  onChanged(
                    SmartPlaylistRule(
                      field: rule.field,
                      operator: currentOp,
                      value: stored,
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RuleSelector extends StatelessWidget {
  const _RuleSelector({
    required this.label,
    required this.foreground,
    required this.background,
  });

  final String label;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 48),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.smLg,
      vertical: AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(AppRadius.artwork),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppSizing.font13,
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
        Icon(
          Icons.keyboard_arrow_down_rounded,
          size: AppSizing.size18,
          color: foreground,
        ),
      ],
    ),
  );
}
