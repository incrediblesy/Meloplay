import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/library/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/library/data/song_catalog.dart';
import 'package:share_plus/share_plus.dart';
import 'package:meloplay/src/shared/presentation/utils/optional_provider.dart';

/// Shared bulk-action handlers used by both `SongsView` and
/// `SmartCollectionScaffold`.
class SongBulkActions {
  const SongBulkActions._();

  static Future<void> playNext(
    BuildContext context,
    List<SongModel> selected,
  ) async {
    if (selected.isEmpty) return;
    final bloc = context.read<PlayerBloc>();
    final l10n = AppLocalizations.of(context);
    final result = await bloc.enqueueSongs(selected, next: true);
    if (!context.mounted || result.succeeded == 0) {
      if (context.mounted) {
        AppSnackBar.show(context, l10n.tr('queueBatchFailed'), isError: true);
      }
      return;
    }
    AppSnackBar.show(
      context,
      l10n.tr('queueBatchResult', {
        'succeeded': result.succeeded,
        'total': selected.length,
        'action': l10n.tr('playNext'),
      }),
      isError: result.failed > 0,
    );
  }

  static Future<void> addToQueue(
    BuildContext context,
    List<SongModel> selected,
  ) async {
    if (selected.isEmpty) return;
    final bloc = context.read<PlayerBloc>();
    final l10n = AppLocalizations.of(context);
    final result = await bloc.enqueueSongs(selected, next: false);
    if (!context.mounted || result.succeeded == 0) {
      if (context.mounted) {
        AppSnackBar.show(context, l10n.tr('queueBatchFailed'), isError: true);
      }
      return;
    }
    AppSnackBar.show(
      context,
      l10n.tr('queueBatchResult', {
        'succeeded': result.succeeded,
        'total': selected.length,
        'action': l10n.tr('addToQueue'),
      }),
      isError: result.failed > 0,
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
              icon: const Icon(Icons.add_rounded, size: AppSizing.size20),
              label: Text(sheetL10n.tr('newPlaylist')),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(AppSizing.buttonRegular),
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
                      sheetL10n.playlistName(playlist.playlist),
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
        '${AppLocalizations.of(context).tr('addedTo')} "${AppLocalizations.of(context).playlistName(target.playlist)}"',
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
    final repo = AppScope.require<SongCatalog>(context);
    var deletedCount = 0;
    var failedCount = 0;
    for (final song in selected) {
      try {
        final deleted = await repo.deleteSong(song);
        if (deleted) {
          deletedCount++;
          playerBloc.add(PlayerRemoveSongById(song.id));
        } else {
          failedCount++;
        }
      } catch (error, stack) {
        failedCount++;
        unawaited(
          ErrorLogger.instance.recordError(error, stack, context: 'DeleteSong'),
        );
      }
    }

    if (!context.mounted) return deletedCount;
    if (deletedCount > 0) {
      maybeRead<LibraryBloc>(context)
        ?..add(GetSongsEvent())
        ..add(GetAlbumsEvent(forceRefresh: true))
        ..add(GetArtistsEvent(forceRefresh: true))
        ..add(GetGenresEvent(forceRefresh: true));
      maybeRead<FavoritesBloc>(context)?.add(FetchFavorites());
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('deleted')} ($deletedCount)',
      );
    } else if (failedCount > 0) {
      AppSnackBar.show(
        context,
        AppLocalizations.of(context).tr('couldNotDeleteSong'),
        isError: true,
      );
    }
    return deletedCount;
  }
}
