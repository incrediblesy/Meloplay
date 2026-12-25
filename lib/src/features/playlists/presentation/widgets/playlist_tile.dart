import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/widgets/app_list_tile.dart';
import 'package:meloplay/src/core/design_system/widgets/app_surface_card.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/shared/media/presentation/playlist_cover.dart';

/// List tile representing a user-created or smart playlist with pin, edit,
/// rename, and delete actions (U04 / P01 / P02).
class PlaylistTile extends StatelessWidget {
  const PlaylistTile({
    super.key,
    required this.playlist,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
    this.onEditDetails,
    this.onTogglePin,
  });

  final Playlist playlist;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback? onEditDetails;
  final VoidCallback? onTogglePin;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final countText = playlist.isSmart
        ? l10n.tr('smartPlaylistRulesCount', {
            'count': playlist.smartDefinition?.rules.length ?? 0,
          })
        : '${playlist.numOfSongs} ${l10n.tr(playlist.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';
    final subtitleText = playlist.description.isNotEmpty
        ? '$countText · ${playlist.description}'
        : countText;

    return AppSurfaceCard(
      color: Colors.transparent,
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.tiny),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xsSm,
        0,
        AppSpacing.xsSm,
      ),
      onTap: onTap,
      child: Row(
        children: [
          PlaylistCoverWidget(
            coverPath: playlist.coverPath,
            isSmart: playlist.isSmart,
            size: AppSizing.size46,
            borderRadius: AppRadius.artwork,
          ),
          const SizedBox(width: AppSpacing.smMd),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        l10n.playlistName(playlist.playlist),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font16,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface,
                        ),
                      ),
                    ),
                    if (playlist.isPinned) ...[
                      const SizedBox(width: AppSpacing.xsSm),
                      Icon(
                        Icons.push_pin_rounded,
                        size: AppSizing.size13,
                        color: colorScheme.primary,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.hairlinePlus),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppSizing.font12,
                    color: ThemeColors.onSurfaceMuted(context),
                  ),
                ),
              ],
            ),
          ),
          AppIconButton(
            icon: Icons.more_vert_rounded,
            size: AppSizing.size20,
            color: ThemeColors.onSurfaceMuted(context),
            tooltip: l10n.tr('options'),
            onPressed: () {
              HapticFeedback.selectionClick();
              _showActionsSheet(context);
            },
          ),
        ],
      ),
    );
  }

  void _showActionsSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    showAppBottomSheet<void>(
      context: context,
      title: l10n.playlistName(playlist.playlist),
      subtitle: playlist.isSmart
          ? l10n.tr('newSmartPlaylist')
          : '${playlist.numOfSongs} ${l10n.tr(playlist.numOfSongs == 1 ? 'songSingular' : 'songPlural')}',
      contentPadding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.xsSm,
        AppSpacing.sm,
        AppSpacing.smMd,
      ),
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onTogglePin != null)
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.artwork),
              ),
              leading: Icon(
                playlist.isPinned
                    ? Icons.push_pin_outlined
                    : Icons.push_pin_rounded,
                size: AppSizing.size19,
                color: colorScheme.onSurface,
              ),
              title: Text(
                l10n.tr(playlist.isPinned ? 'unpinPlaylist' : 'pinPlaylist'),
                style: TextStyle(
                  fontSize: AppSizing.font14,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurface,
                ),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onTogglePin!();
              },
            ),
          if (onEditDetails != null && !playlist.isSmart)
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.artwork),
              ),
              leading: Icon(
                Icons.tune_rounded,
                size: AppSizing.size19,
                color: colorScheme.onSurface,
              ),
              title: Text(
                l10n.tr('editDetails'),
                style: TextStyle(
                  fontSize: AppSizing.font14,
                  fontWeight: FontWeight.w500,
                  color: colorScheme.onSurface,
                ),
              ),
              onTap: () {
                Navigator.of(sheetContext).pop();
                onEditDetails!();
              },
            ),
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.artwork),
            ),
            leading: Icon(
              Icons.edit_outlined,
              size: AppSizing.size19,
              color: colorScheme.onSurface,
            ),
            title: Text(
              l10n.tr('rename'),
              style: TextStyle(
                fontSize: AppSizing.font14,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
            ),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onRename();
            },
          ),
          ListTile(
            dense: true,
            visualDensity: VisualDensity.compact,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.artwork),
            ),
            leading: Icon(
              Icons.delete_outline_rounded,
              size: AppSizing.size19,
              color: colorScheme.error,
            ),
            title: Text(
              l10n.tr('delete'),
              style: TextStyle(
                fontSize: AppSizing.font14,
                fontWeight: FontWeight.w600,
                color: colorScheme.error,
              ),
            ),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onDelete();
            },
          ),
        ],
      ),
    );
  }
}
