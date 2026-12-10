import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

/// Minimal pinned top bar shown while multi-selecting songs.
class SongSelectionHeaderBar extends StatelessWidget {
  const SongSelectionHeaderBar({
    super.key,
    required this.selectedCount,
    required this.allSelected,
    required this.onClose,
    required this.onToggleSelectAll,
  });

  final int selectedCount;
  final bool allSelected;
  final VoidCallback onClose;
  final VoidCallback onToggleSelectAll;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colorScheme.primary.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: l10n.tr('cancel'),
            visualDensity: VisualDensity.compact,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              '$selectedCount ${l10n.tr('selected')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.smMd),
              minimumSize: const Size(0, 34),
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              onToggleSelectAll();
            },
            child: Text(
              allSelected ? l10n.tr('none') : l10n.tr('all'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Floating Material 3 bottom action bar with 5 thumb-reachable labeled actions
/// (`Play Next`, `Queue`, `Playlist`, `Share`, `Delete` or `Remove`).
class SongSelectionActionBar extends StatelessWidget {
  const SongSelectionActionBar({
    super.key,
    required this.hasSelection,
    required this.isBusy,
    required this.onPlayNext,
    required this.onAddToQueue,
    required this.onAddToPlaylist,
    required this.onShare,
    required this.onDelete,
    this.onRemoveFromPlaylist,
  });

  final bool hasSelection;
  final bool isBusy;
  final VoidCallback onPlayNext;
  final VoidCallback onAddToQueue;
  final VoidCallback onAddToPlaylist;
  final VoidCallback onShare;
  final VoidCallback onDelete;
  final VoidCallback? onRemoveFromPlaylist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final enabled = hasSelection && !isBusy;

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadius.sheet),
          border: Border.all(color: ThemeColors.borderColor(context)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.24),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            _ActionItem(
              icon: Icons.queue_play_next_rounded,
              label: l10n.tr('playNext'),
              enabled: enabled,
              onTap: onPlayNext,
            ),
            _ActionItem(
              icon: Icons.queue_music_rounded,
              label: l10n.tr('queueLabel'),
              enabled: enabled,
              onTap: onAddToQueue,
            ),
            _ActionItem(
              icon: Icons.playlist_add_rounded,
              label: l10n.tr('playlistLabel'),
              enabled: enabled,
              onTap: onAddToPlaylist,
            ),
            _ActionItem(
              icon: Icons.share_rounded,
              label: l10n.tr('share'),
              enabled: enabled,
              onTap: onShare,
            ),
            if (onRemoveFromPlaylist != null)
              _ActionItem(
                icon: Icons.playlist_remove_rounded,
                label: l10n.tr('remove'),
                color: colorScheme.error,
                enabled: enabled,
                onTap: onRemoveFromPlaylist!,
              )
            else
              _ActionItem(
                icon: Icons.delete_outline_rounded,
                label: l10n.tr('delete'),
                color: colorScheme.error,
                enabled: enabled,
                onTap: onDelete,
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionItem extends StatelessWidget {
  const _ActionItem({
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final fg = enabled
        ? (color ?? colorScheme.onSurface)
        : colorScheme.onSurface.withValues(alpha: 0.34);

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                onTap();
              }
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 21, color: fg),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
