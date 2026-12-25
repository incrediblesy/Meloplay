import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Compact, horizontally safe controls for the lyrics panel.
///
/// Only the controls needed while reading stay inline; lyric management
/// actions (share, online search, editing, override reset) live in the
/// overflow menu so every target keeps a 48dp hit area.
class PlayerLyricsActionBar extends StatelessWidget {
  const PlayerLyricsActionBar({
    required this.sourceType,
    required this.policy,
    required this.hasLyrics,
    required this.centered,
    required this.offsetMs,
    required this.offsetLabel,
    required this.onNudgeOffset,
    required this.onCycleFontScale,
    required this.onToggleAlignment,
    required this.onShare,
    required this.onResetOverride,
    required this.onSearchOnline,
    required this.onEdit,
    this.badge,
    this.showOffsetControls = false,
    super.key,
  });

  final LyricsSourceType sourceType;
  final OnlineLyricsPolicy policy;
  final bool hasLyrics;
  final bool centered;
  final int offsetMs;
  final String offsetLabel;
  final ValueChanged<int> onNudgeOffset;
  final VoidCallback onCycleFontScale;
  final VoidCallback onToggleAlignment;
  final VoidCallback onShare;
  final VoidCallback onResetOverride;
  final VoidCallback onSearchOnline;
  final VoidCallback onEdit;
  final String? badge;
  final bool showOffsetControls;

  Widget _actionIcon({
    required VoidCallback onPressed,
    required Widget icon,
    required String tooltip,
  }) => IconButton(
    onPressed: onPressed,
    icon: icon,
    tooltip: tooltip,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(
      width: AppSizing.size48,
      height: AppSizing.size48,
    ),
  );

  /// Secondary lyric actions grouped behind a single accessible target.
  Widget _buildOverflowMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final canReset = sourceType == LyricsSourceType.userOverride;
    final canSearch = policy != OnlineLyricsPolicy.off;
    return PopupMenuButton<_LyricsMenuAction>(
      tooltip: l10n.tr('options'),
      padding: EdgeInsets.zero,
      child: SizedBox(
        width: AppSizing.size48,
        height: AppSizing.size48,
        child: Icon(
          Icons.more_vert_rounded,
          size: AppSizing.size20,
          color: colorScheme.onSurface.withValues(alpha: 0.74),
        ),
      ),
      onSelected: (action) {
        HapticFeedback.selectionClick();
        switch (action) {
          case _LyricsMenuAction.share:
            onShare();
          case _LyricsMenuAction.searchOnline:
            onSearchOnline();
          case _LyricsMenuAction.edit:
            onEdit();
          case _LyricsMenuAction.resetOverride:
            onResetOverride();
        }
      },
      itemBuilder: (context) => [
        if (hasLyrics)
          PopupMenuItem(
            value: _LyricsMenuAction.share,
            child: _menuRow(Icons.share_rounded, l10n.tr('shareLyrics')),
          ),
        if (canSearch)
          PopupMenuItem(
            value: _LyricsMenuAction.searchOnline,
            child: _menuRow(
              Icons.travel_explore_rounded,
              l10n.tr('searchOnlineLyrics'),
            ),
          ),
        PopupMenuItem(
          value: _LyricsMenuAction.edit,
          child: _menuRow(Icons.edit_note_rounded, l10n.tr('attachLrc')),
        ),
        if (canReset)
          PopupMenuItem(
            value: _LyricsMenuAction.resetOverride,
            child: _menuRow(
              Icons.restart_alt_rounded,
              l10n.tr('resetLyricsOverride'),
            ),
          ),
      ],
    );
  }

  Widget _menuRow(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: AppSizing.size20),
        const SizedBox(width: AppSpacing.smMd),
        Flexible(
          child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }

  Widget _buildBadge(BuildContext context, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xsSm,
      ),
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        badge!,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: AppSizing.font11,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface.withValues(alpha: 0.7),
        ),
      ),
    );
  }

  Widget _buildOffsetControls(BuildContext context, ColorScheme colorScheme) {
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.artwork),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _offsetButton(
            context,
            label: '-0.5s',
            onTap: () => onNudgeOffset(-500),
          ),
          _offsetButton(
            context,
            label: offsetLabel,
            onTap: offsetMs != 0 ? () => onNudgeOffset(0) : null,
            color: offsetMs != 0
                ? colorScheme.primary
                : colorScheme.onSurface.withValues(alpha: 0.6),
            tabular: true,
          ),
          _offsetButton(
            context,
            label: '+0.5s',
            onTap: () => onNudgeOffset(500),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineActions(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _actionIcon(
          onPressed: onCycleFontScale,
          icon: const Icon(Icons.format_size_rounded, size: AppSizing.size19),
          tooltip: l10n.tr('lyricsFontSize'),
        ),
        _actionIcon(
          onPressed: onToggleAlignment,
          icon: Icon(
            centered
                ? Icons.format_align_center_rounded
                : Icons.format_align_left_rounded,
            size: AppSizing.size19,
          ),
          tooltip: l10n.tr('lyricsAlignment'),
        ),
        _buildOverflowMenu(context),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.smMd,
        0,
        AppSpacing.xsSm,
        AppSpacing.xxs,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact =
              constraints.maxWidth < 420 ||
              (badge != null &&
                  showOffsetControls &&
                  constraints.maxWidth < 520);
          if (!compact || badge == null) {
            return Row(
              children: [
                if (badge != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: AppSpacing.xsSm,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 124),
                      child: _buildBadge(context, colorScheme),
                    ),
                  ),
                if (showOffsetControls)
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: _buildOffsetControls(context, colorScheme),
                    ),
                  ),
                const Spacer(),
                _buildInlineActions(context),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: _buildBadge(context, colorScheme),
                ),
              ),
              Row(
                children: [
                  if (showOffsetControls)
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: _buildOffsetControls(context, colorScheme),
                      ),
                    ),
                  const Spacer(),
                  _buildInlineActions(context),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _offsetButton(
    BuildContext context, {
    required String label,
    required VoidCallback? onTap,
    Color? color,
    bool tabular = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: onTap,
      child: SizedBox(
        height: AppSizing.size48,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xsLg),
            child: Text(
              label,
              style: TextStyle(
                fontSize: AppSizing.font11,
                fontWeight: FontWeight.w700,
                fontFeatures: tabular
                    ? const [FontFeature.tabularFigures()]
                    : null,
                color: color ?? colorScheme.onSurface.withValues(alpha: 0.78),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _LyricsMenuAction { share, searchOnline, edit, resetOverride }
