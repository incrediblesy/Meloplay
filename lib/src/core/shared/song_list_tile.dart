import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

import 'package:meloplay/src/core/extensions/int_extensions.dart';
import 'package:meloplay/src/core/helpers/helpers.dart';
import 'package:meloplay/src/core/helpers/show_player_sheet.dart';
import 'package:meloplay/src/core/shared/add_to_playlist_dialog.dart';
import 'package:meloplay/src/core/shared/animated_eq_bars.dart';
import 'package:meloplay/src/core/shared/app_dialog.dart';
import 'package:meloplay/src/core/shared/cached_artwork.dart';
import 'package:meloplay/src/core/shared/track_info_sheet.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class SongListTile extends StatefulWidget {
  final SongModel song;
  final List<SongModel> songs;
  final bool showAlbumArt;
  final bool isSelectionMode;
  final bool isSelected;
  final ValueChanged<bool?>? onSelectionChanged;

  // For queue
  final bool isQueueMode;
  final VoidCallback? removeFromQueue;
  final VoidCallback? onRemoveFromPlaylist;

  const SongListTile({
    super.key,
    required this.song,
    required this.songs,
    this.showAlbumArt = true,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onSelectionChanged,
    this.isQueueMode = false,
    this.removeFromQueue,
    this.onRemoveFromPlaylist,
  });

  @override
  State<SongListTile> createState() => _SongListTileState();
}

class _SongListTileState extends State<SongListTile> {
  @override
  Widget build(BuildContext context) {
    if (widget.isSelectionMode) {
      return _buildSelectionTile();
    }

    final songId = widget.song.id.toString();
    return BlocSelector<PlayerBloc, PlayerState, bool>(
      selector: (state) => state.currentSong?.id == songId,
      builder: (context, isCurrent) {
        return _buildNormalTile(isCurrent);
      },
    );
  }

  Widget _buildNormalTile(bool isCurrent) {
    final colorScheme = Theme.of(context).colorScheme;

    final tile = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: isCurrent
            ? colorScheme.primary.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (isCurrent) {
              showPlayerSheet(context);
            } else {
              context.read<PlayerBloc>().add(
                PlayerLoadPlaylist(
                  mediaItem: widget.song.toMediaItem(),
                  playlist: widget.songs,
                ),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                if (widget.showAlbumArt) ...[
                  _buildLeading(isCurrent),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTitle(isCurrent, context),
                      const SizedBox(height: 3),
                      _buildSubtitle(),
                    ],
                  ),
                ),
                _buildTrailing(context, isCurrent),
              ],
            ),
          ),
        ),
      ),
    );

    return tile;
  }

  Widget _buildSelectionTile() {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Material(
        color: widget.isSelected
            ? colorScheme.primary.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => widget.onSelectionChanged?.call(!widget.isSelected),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                if (widget.showAlbumArt) ...[
                  CachedArtwork(
                    id: widget.song.albumId ?? 0,
                    type: ArtworkType.ALBUM,
                    size: 48,
                    decodeSize: 96,
                    borderRadius: 10,
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: widget.isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: widget.isSelected
                              ? colorScheme.primary
                              : colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      _buildSubtitle(),
                    ],
                  ),
                ),
                Checkbox(
                  value: widget.isSelected,
                  onChanged: widget.onSelectionChanged,
                  activeColor: colorScheme.primary,
                  checkColor: colorScheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLeading(bool isCurrent) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CachedArtwork(
            id: widget.song.albumId ?? 0,
            type: ArtworkType.ALBUM,
            fallbackAudioId: widget.song.id,
            size: 48,
            decodeSize: 256,
            borderRadius: 10,
          ),
          if (isCurrent)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.black.withValues(alpha: 0.52),
              ),
              child: Center(
                child: BlocSelector<PlayerBloc, PlayerState, bool>(
                  selector: (state) => state.isPlaying,
                  builder: (context, isPlaying) {
                    return AnimatedEqBars(
                      isPlaying: isPlaying,
                      color: colorScheme.primary,
                      size: 20,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTitle(bool isCurrent, BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Text(
      widget.song.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
        color: isCurrent ? colorScheme.primary : colorScheme.onSurface,
        fontSize: 15,
        letterSpacing: -0.1,
      ),
    );
  }

  Widget _buildSubtitle() {
    final artist = widget.song.artist ?? 'Unknown';
    final duration = widget.song.duration ?? 0;
    return Text(
      '$artist • ${duration.toHms()}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12.5,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
      ),
    );
  }

  Widget _buildTrailing(BuildContext context, bool isPlaying) {
    // If in queue mode, show reorder and remove button
    if (widget.isQueueMode) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.close),
            color: Theme.of(context).colorScheme.primary,
            onPressed: widget.removeFromQueue,
          ),
          const SizedBox(width: 8),
          Icon(Icons.drag_handle, color: Theme.of(context).colorScheme.primary),
        ],
      );
    }

    // Original popup menu for normal mode
    if (widget.isSelectionMode) {
      return Checkbox(
        value: widget.isSelected,
        onChanged: widget.onSelectionChanged,
        activeColor: Theme.of(context).colorScheme.primary,
      );
    }
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert),
      onSelected: (value) {
        switch (value) {
          case 'play_next':
            _addToQueueNext();
            break;
          case 'add_to_queue':
            _addToQueue();
            break;
          case 'add_to_playlist':
            _showAddToPlaylistDialog();
            break;
          case 'delete':
            _showDeleteConfirmationDialog();
            break;
          case 'share':
            shareSong(context, widget.song.data, widget.song.title);
            break;
          case 'details':
            showTrackInfoSheet(context, widget.song);
            break;
          case 'remove_from_playlist':
            widget.onRemoveFromPlaylist?.call();
            break;
        }
      },
      itemBuilder: (context) {
        final l10n = AppLocalizations.of(context);
        return [
          if (widget.onRemoveFromPlaylist != null)
            PopupMenuItem(
              value: 'remove_from_playlist',
              child: Row(
                children: [
                  const Icon(Icons.playlist_remove_rounded, size: 20),
                  const SizedBox(width: 12),
                  Text(l10n.tr('removeFromPlaylist')),
                ],
              ),
            ),
          PopupMenuItem(
            value: 'details',
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, size: 20),
                const SizedBox(width: 12),
                Text(l10n.tr('trackDetails')),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'play_next',
            child: Row(
              children: [
                const Icon(Icons.playlist_play, size: 20),
                const SizedBox(width: 12),
                Text(l10n.tr('playNext')),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'add_to_queue',
            child: Row(
              children: [
                const Icon(Icons.queue_music, size: 20),
                const SizedBox(width: 12),
                Text(l10n.tr('addToQueue')),
              ],
            ),
          ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: 'add_to_playlist',
            child: Row(
              children: [
                const Icon(Icons.playlist_add, size: 20),
                const SizedBox(width: 12),
                Text(l10n.tr('addToPlaylist')),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'share',
            child: Row(
              children: [
                const Icon(Icons.share, size: 20),
                const SizedBox(width: 12),
                Text(l10n.tr('share')),
              ],
            ),
          ),
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                const Icon(Icons.delete_outline, size: 20, color: Colors.red),
                const SizedBox(width: 12),
                Text(
                  l10n.tr('delete'),
                  style: const TextStyle(color: Colors.red),
                ),
              ],
            ),
          ),
        ];
      },
    );
  }

  void _addToQueue() {
    context.read<PlayerBloc>().add(PlayerAddToQueue(widget.song));
    AppSnackBar.show(context, 'Added to queue: ${widget.song.title}');
  }

  void _addToQueueNext() {
    context.read<PlayerBloc>().add(PlayerAddToQueueNext(widget.song));
    AppSnackBar.show(context, 'Playing next: ${widget.song.title}');
  }

  void _showAddToPlaylistDialog() {
    showAddToPlaylistSheet(context, widget.song);
  }

  Future<void> _showDeleteConfirmationDialog() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: l10n.tr('deleteSongTitle'),
      message:
          '${l10n.tr('delete')} "${widget.song.title}"?',
      confirmLabel: l10n.tr('delete'),
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;

    context.read<PlayerBloc>().add(PlayerRemoveSongById(widget.song.id));
    context.read<SongBloc>().add(DeleteSong(widget.song));
    context.read<HomeBloc>().add(GetSongsEvent());
    AppSnackBar.show(context, 'Deleted "${widget.song.title}"');
  }
}
