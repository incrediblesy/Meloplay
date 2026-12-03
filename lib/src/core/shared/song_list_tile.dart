import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

import 'package:meloplay/src/core/extensions/int_extensions.dart';
import 'package:meloplay/src/core/helpers/helpers.dart';
import 'package:meloplay/src/core/helpers/show_player_sheet.dart';
import 'package:meloplay/src/core/shared/add_to_playlist_dialog.dart';
import 'package:meloplay/src/core/shared/animated_eq_bars.dart';
import 'package:meloplay/src/core/shared/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/app_dialog.dart';
import 'package:meloplay/src/core/shared/cached_artwork.dart';
import 'package:meloplay/src/core/shared/current_song_scope.dart';
import 'package:meloplay/src/core/shared/track_info_sheet.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class SongListTile extends StatefulWidget {
  final SongModel song;
  final List<SongModel> songs;
  final bool showAlbumArt;
  final int? trackNumber;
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
    this.trackNumber,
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
    final scopedIsCurrent = CurrentSongScope.maybeIsCurrent(context, songId);
    if (scopedIsCurrent != null) {
      return _buildNormalTile(scopedIsCurrent);
    }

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
      padding: const EdgeInsets.fromLTRB(8, 2, 4, 2),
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
            padding: const EdgeInsets.fromLTRB(8, 7, 0, 7),
            child: Row(
              children: [
                if (widget.showAlbumArt) ...[
                  _buildLeading(isCurrent),
                  const SizedBox(width: 12),
                ] else if (widget.trackNumber != null) ...[
                  _buildTrackNumberLeading(isCurrent),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTitle(isCurrent, context),
                      const SizedBox(height: 2.5),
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
      padding: const EdgeInsets.fromLTRB(8, 2, 4, 2),
      child: Material(
        color: widget.isSelected
            ? colorScheme.primary.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => widget.onSelectionChanged?.call(!widget.isSelected),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 7, 0, 7),
            child: Row(
              children: [
                if (widget.showAlbumArt) ...[
                  CachedArtwork(
                    id: widget.song.albumId ?? 0,
                    type: ArtworkKind.album,
                    size: 48,
                    decodeSize: 128,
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
                      const SizedBox(height: 2.5),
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

  Widget _buildTrackNumberLeading(bool isCurrent) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 32,
      height: 44,
      child: Center(
        child: isCurrent
            ? BlocSelector<PlayerBloc, PlayerState, bool>(
                selector: (state) => state.isPlaying,
                builder: (context, isPlaying) => AnimatedEqBars(
                  isPlaying: isPlaying,
                  color: colorScheme.primary,
                  size: 16,
                ),
              )
            : Text(
                '${widget.trackNumber}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
      ),
    );
  }

  Widget _buildLeading(bool isCurrent) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: colorScheme.onSurface.withValues(alpha: isDark ? 0.12 : 0.08),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CachedArtwork(
            id: widget.song.albumId ?? 0,
            type: ArtworkKind.album,
            fallbackAudioId: widget.song.id,
            size: 48,
            decodeSize: 128,
            borderRadius: 9,
          ),
          if (isCurrent)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9),
                color: Colors.black.withValues(alpha: 0.52),
              ),
              child: Center(
                child: BlocSelector<PlayerBloc, PlayerState, bool>(
                  selector: (state) => state.isPlaying,
                  builder: (context, isPlaying) {
                    return AnimatedEqBars(
                      isPlaying: isPlaying,
                      color: colorScheme.primary,
                      size: 19,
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
    return Text(
      artist,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 12.5,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
      ),
    );
  }

  Widget _buildDurationLabel(BuildContext context) {
    final duration = widget.song.duration ?? 0;
    if (duration <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Text(
        duration.toHms(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
        ),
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
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildDurationLabel(context),
        IconButton(
          icon: Icon(
            Icons.more_vert_rounded,
            size: 20,
            color: Theme.of(
              context,
            ).colorScheme.onSurface.withValues(alpha: 0.65),
          ),
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          onPressed: () {
            HapticFeedback.selectionClick();
            _showSongActionsSheet(context);
          },
        ),
      ],
    );
  }

  void _showSongActionsSheet(BuildContext context) {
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
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
        minLeadingWidth: 24,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: Icon(icon, size: 19, color: fg),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: fg,
          ),
        ),
        onTap: onTap,
      );
    }

    showAppBottomSheet<void>(
      context: context,
      title: widget.song.title,
      subtitle: widget.song.artist ?? 'Unknown Artist',
      contentPadding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.onRemoveFromPlaylist != null)
            actionTile(
              icon: Icons.playlist_remove_rounded,
              label: l10n.tr('removeFromPlaylist'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                widget.onRemoveFromPlaylist?.call();
              },
            ),
          actionTile(
            icon: Icons.playlist_play_rounded,
            label: l10n.tr('playNext'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              _addToQueueNext();
            },
          ),
          actionTile(
            icon: Icons.queue_music_rounded,
            label: l10n.tr('addToQueue'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              _addToQueue();
            },
          ),
          actionTile(
            icon: Icons.playlist_add_rounded,
            label: l10n.tr('addToPlaylist'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              _showAddToPlaylistDialog();
            },
          ),
          actionTile(
            icon: Icons.info_outline_rounded,
            label: l10n.tr('trackDetails'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              showTrackInfoSheet(context, widget.song);
            },
          ),
          actionTile(
            icon: Icons.share_rounded,
            label: l10n.tr('share'),
            onTap: () {
              Navigator.of(sheetContext).pop();
              shareSong(context, widget.song.data, widget.song.title);
            },
          ),
          const Divider(height: 12),
          actionTile(
            icon: Icons.delete_outline_rounded,
            label: l10n.tr('delete'),
            color: colorScheme.error,
            onTap: () {
              Navigator.of(sheetContext).pop();
              _showDeleteConfirmationDialog();
            },
          ),
        ],
      ),
    );
  }

  void _addToQueue() {
    context.read<PlayerBloc>().add(PlayerAddToQueue(widget.song));
    AppSnackBar.show(
      context,
      '${AppLocalizations.of(context).tr('addedToQueue')}: ${widget.song.title}',
    );
  }

  void _addToQueueNext() {
    context.read<PlayerBloc>().add(PlayerAddToQueueNext(widget.song));
    AppSnackBar.show(
      context,
      '${AppLocalizations.of(context).tr('playingNext')}: ${widget.song.title}',
    );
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

    try {
      final deleted = await sl<SongRepository>().deleteSong(widget.song);
      if (!mounted) return;
      if (!deleted) return;

      context.read<PlayerBloc>().add(PlayerRemoveSongById(widget.song.id));
      context.read<HomeBloc>().add(GetSongsEvent());
      AppSnackBar.show(context, '${l10n.tr('deleted')} "${widget.song.title}"');
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          '${l10n.tr('couldNotDeleteSong')}: $e',
          isError: true,
        );
      }
    }
  }
}
