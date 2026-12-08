import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/sheets/app_dialog.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:share_plus/share_plus.dart';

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

/// Shared bulk-action handlers used by both `SongsView` and
/// `SmartCollectionScaffold`.
class SongBulkActions {
  const SongBulkActions._();

  static void playNext(BuildContext context, List<SongModel> selected) {
    if (selected.isEmpty) return;
    final bloc = context.read<PlayerBloc>();
    for (final song in selected.reversed) {
      bloc.add(PlayerAddToQueueNext(song));
    }
    final l10n = AppLocalizations.of(context);
    AppSnackBar.show(
      context,
      '${selected.length} ${l10n.tr(selected.length == 1 ? 'songSingular' : 'songPlural')} • ${l10n.tr('playNext')}',
    );
  }

  static void addToQueue(BuildContext context, List<SongModel> selected) {
    if (selected.isEmpty) return;
    final bloc = context.read<PlayerBloc>();
    for (final song in selected) {
      bloc.add(PlayerAddToQueue(song));
    }
    final l10n = AppLocalizations.of(context);
    AppSnackBar.show(
      context,
      '${selected.length} ${l10n.tr(selected.length == 1 ? 'songSingular' : 'songPlural')} • ${l10n.tr('addToQueue')}',
    );
  }

  /// Shows playlist picker sheet and adds [selected] songs. Returns `true` if
  /// songs were added so the caller can exit selection mode.
  static Future<bool> addToPlaylist(
    BuildContext context,
    List<SongModel> selected,
  ) async {
    if (selected.isEmpty) return false;
    final cubit = context.read<PlaylistsCubit>();
    await cubit.queryPlaylists();
    if (!context.mounted) return false;

    final state = cubit.state;
    final playlists = state is PlaylistsLoaded
        ? state.playlists
        : const <Never>[];
    final l10n = AppLocalizations.of(context);

    // Pop the sheet with the chosen playlist ID, or -1 to create a new playlist,
    // then run the async DB operations *after* the sheet closes so callers
    // reliably await completion before exiting selection mode.
    final chosenId = await showAppBottomSheet<int>(
      context: context,
      title: '${l10n.tr('addToPlaylist')} (${selected.length})',
      subtitle: l10n.tr('choosePlaylist'),
      builder: (sheetContext) {
        final sheetL10n = AppLocalizations.of(sheetContext);
        if (playlists.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(sheetL10n.tr('noPlaylists')),
                const SizedBox(height: AppSpacing.smMd),
                FilledButton.icon(
                  onPressed: () => Navigator.of(sheetContext).pop(-1),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(sheetL10n.tr('createPlaylist')),
                ),
              ],
            ),
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => Navigator.of(sheetContext).pop(-1),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(sheetL10n.tr('newPlaylist')),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: playlists.length,
                itemBuilder: (_, index) {
                  final playlist = playlists[index];
                  return ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    leading: const Icon(Icons.playlist_play_rounded),
                    title: Text(
                      playlist.playlist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${playlist.numOfSongs} ${sheetL10n.tr(playlist.numOfSongs == 1 ? 'songSingular' : 'songPlural')}',
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(playlist.id),
                  );
                },
              ),
            ),
          ],
        );
      },
    );

    if (chosenId == null || !context.mounted) return false;

    if (chosenId == -1) {
      final name = await showAppTextInputDialog(
        context: context,
        title: l10n.tr('newPlaylist'),
        hintText: l10n.tr('playlistName'),
        confirmLabel: l10n.tr('create'),
      );
      if (name == null || !context.mounted) return false;
      final createdId = await cubit.createPlaylistWithSongs(name, selected);
      if (createdId == null) return false;
      if (context.mounted) {
        AppSnackBar.show(
          context,
          '${AppLocalizations.of(context).tr('addedTo')} "$name"',
        );
      }
      return true;
    }

    final target = playlists.where((p) => p.id == chosenId).firstOrNull;
    if (target == null) return false;
    var anyAdded = false;
    for (final song in selected) {
      final ok = await cubit.addToPlaylist(target.id, song);
      if (ok) anyAdded = true;
    }
    if (anyAdded && context.mounted) {
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('addedTo')} "${target.playlist}"',
      );
    }
    return anyAdded;
  }

  /// Shares all existing audio files in [selected]. Returns `true` if share
  /// sheet was launched.
  static Future<bool> shareSongs(
    BuildContext context,
    List<SongModel> selected,
  ) async {
    if (selected.isEmpty) return false;
    final files = <XFile>[];
    for (final song in selected) {
      if (song.data.isNotEmpty && File(song.data).existsSync()) {
        files.add(XFile(song.data));
      }
    }
    if (files.isEmpty) {
      if (context.mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('noShareableFiles'),
          isError: true,
        );
      }
      return false;
    }

    await SharePlus.instance.share(
      ShareParams(
        files: files,
        text: selected.length == 1 ? selected.first.title : null,
      ),
    );
    return true;
  }

  /// Confirms and deletes [selected] songs from storage, queue, and library.
  /// Returns the number of deleted tracks.
  static Future<int> deleteSongs(
    BuildContext context,
    List<SongModel> selected,
  ) async {
    if (selected.isEmpty) return 0;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: '${l10n.tr('delete')} (${selected.length})',
      message: l10n.tr('deleteSongsConfirm'),
      confirmLabel: l10n.tr('delete'),
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !context.mounted) return 0;

    final playerBloc = context.read<PlayerBloc>();
    final repo = sl<SongRepository>();
    var deletedCount = 0;
    for (final song in selected) {
      try {
        final deleted = await repo.deleteSong(song);
        if (deleted) {
          deletedCount++;
          playerBloc.add(PlayerRemoveSongById(song.id));
        }
      } catch (_) {}
    }

    if (!context.mounted) return deletedCount;
    if (deletedCount > 0) {
      try {
        final homeBloc = context.read<HomeBloc>();
        homeBloc.add(GetSongsEvent());
        homeBloc.add(GetAlbumsEvent(forceRefresh: true));
        homeBloc.add(GetArtistsEvent(forceRefresh: true));
        homeBloc.add(GetGenresEvent(forceRefresh: true));
      } catch (_) {}
      try {
        context.read<FavoritesBloc>().add(FetchFavorites());
      } catch (_) {}
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('deleted')} ($deletedCount)',
      );
    }
    return deletedCount;
  }
}
