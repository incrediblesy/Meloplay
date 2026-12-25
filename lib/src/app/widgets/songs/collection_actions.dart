import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Plays a collection of songs fetched asynchronously.
Future<void> playCollection(
  BuildContext context,
  Future<List<SongModel>> Function() fetchSongs, {
  bool shuffle = false,
}) async {
  unawaited(HapticFeedback.lightImpact());
  final playerBloc = context.read<PlayerBloc>();
  final songs = await fetchSongs();
  if (!context.mounted) return;
  if (songs.isEmpty) {
    AppSnackBar.show(
      context,
      AppLocalizations.of(context).tr('noSongsFound'),
      isError: true,
    );
    return;
  }

  final ordered = List<SongModel>.from(songs);
  if (shuffle) {
    ordered.shuffle();
  }
  playerBloc.add(PlayerSetShuffle(shuffle));
  playerBloc.add(
    PlayerLoadPlaylist(
      mediaItem: ordered.first.toMediaItem(),
      playlist: ordered,
    ),
  );
}

/// Shows a consistent action sheet for an album, artist, or playlist card.
Future<void> showCollectionActionsSheet({
  required BuildContext context,
  required String title,
  required String subtitle,
  required Future<List<SongModel>> Function() fetchSongs,
}) {
  HapticFeedback.mediumImpact();
  return showAppBottomSheet<void>(
    context: context,
    title: title,
    subtitle: subtitle,
    builder: (sheetContext) {
      final l10n = AppLocalizations.of(sheetContext);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ActionTile(
            icon: Icons.play_arrow_rounded,
            label: l10n.tr('play'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              playCollection(context, fetchSongs);
            },
          ),
          _ActionTile(
            icon: Icons.shuffle_rounded,
            label: l10n.tr('shuffle'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              playCollection(context, fetchSongs, shuffle: true);
            },
          ),
          _ActionTile(
            icon: Icons.playlist_play_rounded,
            label: l10n.tr('playNext'),
            onTap: () async {
              Navigator.of(sheetContext).pop();
              final playerBloc = context.read<PlayerBloc>();
              final songs = await fetchSongs();
              if (!context.mounted) return;
              if (songs.isEmpty) {
                AppSnackBar.show(
                  context,
                  AppLocalizations.of(context).tr('noSongsFound'),
                  isError: true,
                );
                return;
              }
              for (final song in songs.reversed) {
                playerBloc.add(PlayerAddToQueueNext(song));
              }
              final ctxL10n = AppLocalizations.of(context);
              AppSnackBar.show(
                context,
                '${songs.length} ${ctxL10n.tr(songs.length == 1 ? 'songSingular' : 'songPlural')} • ${ctxL10n.tr('playNext')}',
              );
            },
          ),
          _ActionTile(
            icon: Icons.queue_music_rounded,
            label: l10n.tr('addToQueue'),
            onTap: () async {
              Navigator.of(sheetContext).pop();
              final playerBloc = context.read<PlayerBloc>();
              final songs = await fetchSongs();
              if (!context.mounted) return;
              if (songs.isEmpty) {
                AppSnackBar.show(
                  context,
                  AppLocalizations.of(context).tr('noSongsFound'),
                  isError: true,
                );
                return;
              }
              for (final song in songs) {
                playerBloc.add(PlayerAddToQueue(song));
              }
              final ctxL10n = AppLocalizations.of(context);
              AppSnackBar.show(
                context,
                '${songs.length} ${ctxL10n.tr(songs.length == 1 ? 'songSingular' : 'songPlural')} • ${ctxL10n.tr('addToQueue')}',
              );
            },
          ),
        ],
      );
    },
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: colorScheme.primary),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      onTap: onTap,
    );
  }
}
