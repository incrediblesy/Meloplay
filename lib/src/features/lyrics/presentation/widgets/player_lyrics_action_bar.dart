import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';

/// Compact, horizontally scrollable controls for the lyrics panel.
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

  Widget _compactActionIcon({
    required VoidCallback onPressed,
    required Widget icon,
    required String tooltip,
  }) => IconButton(
    onPressed: onPressed,
    icon: icon,
    tooltip: tooltip,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 34, height: 34),
    visualDensity: VisualDensity.compact,
    style: IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 12, 2),
      child: Row(
        children: [
          if (badge != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.onSurface.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
            )
          else if (showOffsetControls)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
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
            ),
          const SizedBox(width: 6),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _compactActionIcon(
                      onPressed: onCycleFontScale,
                      icon: const Icon(Icons.format_size_rounded, size: 18),
                      tooltip: l10n.tr('lyricsFontSize'),
                    ),
                    _compactActionIcon(
                      onPressed: onToggleAlignment,
                      icon: Icon(
                        centered
                            ? Icons.format_align_center_rounded
                            : Icons.format_align_left_rounded,
                        size: 18,
                      ),
                      tooltip: l10n.tr('lyricsAlignment'),
                    ),
                    if (hasLyrics)
                      _compactActionIcon(
                        onPressed: onShare,
                        icon: const Icon(Icons.share_rounded, size: 18),
                        tooltip: l10n.tr('shareLyrics'),
                      ),
                    if (sourceType == LyricsSourceType.userOverride)
                      _compactActionIcon(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          onResetOverride();
                        },
                        icon: Icon(
                          Icons.restart_alt_rounded,
                          size: 19,
                          color: colorScheme.primary,
                        ),
                        tooltip: l10n.tr('resetLyricsOverride'),
                      ),
                    if (policy != OnlineLyricsPolicy.off)
                      _compactActionIcon(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          onSearchOnline();
                        },
                        icon: Icon(
                          Icons.refresh_rounded,
                          size: 19,
                          color: colorScheme.onSurface.withValues(alpha: 0.72),
                        ),
                        tooltip: l10n.tr('searchOnlineLyrics'),
                      ),
                    _compactActionIcon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onEdit();
                      },
                      icon: Icon(
                        Icons.edit_note_rounded,
                        size: 20,
                        color: colorScheme.onSurface.withValues(alpha: 0.72),
                      ),
                      tooltip: l10n.tr('attachLrc'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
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
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
            color: color ?? colorScheme.onSurface.withValues(alpha: 0.78),
          ),
        ),
      ),
    );
  }
}
