import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/app/widgets/sheets/add_to_playlist_dialog.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/shared/presentation/sheets/track_info_sheet.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/library/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';
import 'package:share_plus/share_plus.dart';
import 'package:meloplay/src/shared/presentation/utils/optional_provider.dart';

/// Displays the 3-dot options bottom sheet for a [SongModel].
void showSongOptionsSheet(
  BuildContext context, {
  required SongModel song,
  VoidCallback? onRemoveFromPlaylist,
}) {
  final l10n = AppLocalizations.of(context);
  final colorScheme = Theme.of(context).colorScheme;

  Widget actionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    final fg = color ?? colorScheme.onSurface;
    return ListTile(
      minTileHeight: 48,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.smMd,
        vertical: AppSpacing.xxs,
      ),
      minLeadingWidth: 24,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      leading: Icon(icon, size: AppSizing.size19, color: fg),
      title: Text(
        label,
        style: TextStyle(
          fontSize: AppSizing.font14,
          fontWeight: FontWeight.w500,
          color: fg,
        ),
      ),
      onTap: onTap,
    );
  }

  showAppBottomSheet<void>(
    context: context,
    title: song.title,
    subtitle: l10n.mediaLabel(song.artist, fallback: l10n.tr('unknown')),
    contentPadding: const EdgeInsets.fromLTRB(
      AppSpacing.sm,
      AppSpacing.xsSm,
      AppSpacing.sm,
      AppSpacing.smMd,
    ),
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onRemoveFromPlaylist != null)
          actionTile(
            icon: Icons.playlist_remove_rounded,
            label: l10n.tr('removeFromPlaylist'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onRemoveFromPlaylist();
            },
          ),
        actionTile(
          icon: Icons.playlist_play_rounded,
          label: l10n.tr('playNext'),
          onTap: () {
            Navigator.of(sheetContext).pop();
            unawaited(_enqueueWithConfirmation(context, song, playNext: true));
          },
        ),
        actionTile(
          icon: Icons.queue_music_rounded,
          label: l10n.tr('addToQueue'),
          onTap: () {
            Navigator.of(sheetContext).pop();
            unawaited(_enqueueWithConfirmation(context, song, playNext: false));
          },
        ),
        actionTile(
          icon: Icons.playlist_add_rounded,
          label: l10n.tr('addToPlaylist'),
          onTap: () {
            Navigator.of(sheetContext).pop();
            showAddToPlaylistSheet(context, song);
          },
        ),
        actionTile(
          icon: Icons.info_outline_rounded,
          label: l10n.tr('trackDetails'),
          onTap: () {
            Navigator.of(sheetContext).pop();
            showTrackInfoSheet(context, song);
          },
        ),
        actionTile(
          icon: Icons.edit_outlined,
          label: l10n.tr('editTags'),
          onTap: () {
            Navigator.of(sheetContext).pop();
            Navigator.of(context)
                .pushNamed(AppRouter.tagEditorRoute, arguments: song);
          },
        ),
        actionTile(
          icon: Icons.share_rounded,
          label: l10n.tr('share'),
          onTap: () {
            Navigator.of(sheetContext).pop();
            shareSong(context, song.data, song.title);
          },
        ),
        const Divider(height: AppSizing.size12),
        actionTile(
          icon: Icons.delete_outline_rounded,
          label: l10n.tr('delete'),
          color: colorScheme.error,
          onTap: () {
            Navigator.of(sheetContext).pop();
            unawaited(_confirmAndDeleteSong(context, song));
          },
        ),
      ],
    ),
  );
}

Future<void> shareSong(
  BuildContext context,
  String songPath,
  String songName,
) async {
  final songFile = XFile(songPath);
  final shareParams = ShareParams(files: [songFile], text: songName);
  try {
    await SharePlus.instance.share(shareParams);
  } catch (error, stack) {
    if (context.mounted) {
      AppSnackBar.show(
        context,
        AppLocalizations.of(context).tr('shareFailed'),
        isError: true,
      );
    }
    unawaited(
      ErrorLogger.instance.recordError(error, stack, context: 'ShareSong'),
    );
  }
}

Future<void> _enqueueWithConfirmation(
  BuildContext context,
  SongModel song, {
  required bool playNext,
}) async {
  final l10n = AppLocalizations.of(context);
  if (song.uri == null || song.uri!.isEmpty) {
    AppSnackBar.show(context, l10n.tr('error'), isError: true);
    return;
  }
  final bloc = context.read<PlayerBloc>();
  final result = await bloc.enqueueSongs([song], next: playNext);
  if (!context.mounted) return;
  if (result.succeeded == 0) {
    AppSnackBar.show(context, l10n.tr('queueBatchFailed'), isError: true);
    return;
  }
  AppSnackBar.show(
    context,
    '${l10n.tr(playNext ? 'playingNext' : 'addedToQueue')}: ${song.title}',
  );
}

Future<void> _confirmAndDeleteSong(BuildContext context, SongModel song) async {
  final l10n = AppLocalizations.of(context);
  final confirmed = await showAppConfirmDialog(
    context: context,
    title: l10n.tr('deleteSongTitle'),
    message: '${l10n.tr('delete')} "${song.title}"?',
    confirmLabel: l10n.tr('delete'),
    isDestructive: true,
    icon: Icons.delete_outline_rounded,
  );
  if (!confirmed || !context.mounted) return;

  try {
    final deleted = await context.read<SongBloc>().deleteSong(song);
    if (!context.mounted) return;
    if (!deleted) {
      AppSnackBar.show(context, l10n.tr('couldNotDeleteSong'), isError: true);
      return;
    }

    context.read<PlayerBloc>().add(PlayerRemoveSongById(song.id));
    maybeRead<LibraryBloc>(context)
      ?..add(GetSongsEvent())
      ..add(GetAlbumsEvent(forceRefresh: true))
      ..add(GetArtistsEvent(forceRefresh: true))
      ..add(GetGenresEvent(forceRefresh: true));
    maybeRead<FavoritesBloc>(context)?.add(FetchFavorites());
    AppSnackBar.show(context, '${l10n.tr('deleted')} "${song.title}"');
  } catch (error, stack) {
    if (context.mounted) {
      AppSnackBar.show(context, l10n.tr('couldNotDeleteSong'), isError: true);
    }
    unawaited(
      ErrorLogger.instance.recordError(error, stack, context: 'DeleteSong'),
    );
  }
}
