import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/helpers/m3u_helper.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/sheets/app_dialog.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/core/shared/layout/marquee_text.dart';
import 'package:meloplay/src/core/shared/layout/media_collection_header.dart';
import 'package:meloplay/src/core/shared/songs/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/layout/smart_collection_scaffold.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:share_plus/share_plus.dart';

class PlaylistDetailsPage extends StatefulWidget {
  const PlaylistDetailsPage({super.key, required this.playlist});

  final Playlist playlist;

  @override
  State<PlaylistDetailsPage> createState() => _PlaylistDetailsPageState();
}

class _PlaylistDetailsPageState extends State<PlaylistDetailsPage> {
  List<SongModel> _songs = [];
  late String _playlistName;
  Color? _ambientColor;
  int? _lastColorSongId;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _playlistName = widget.playlist.playlist;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PlaylistsCubit>().queryPlaylistSongs(widget.playlist.id);
      }
    });
  }

  void _resolveAmbientColor(List<SongModel> songs) {
    if (songs.isEmpty) return;
    final firstId = songs.first.id;
    if (_lastColorSongId == firstId) return;
    _lastColorSongId = firstId;

    final cached = ArtworkColorExtractor.peek(firstId);
    if (cached != null) {
      _ambientColor = cached;
      return;
    }
    unawaited(
      ArtworkColorExtractor.extractForSong(firstId).then((color) {
        if (!mounted || _lastColorSongId != firstId || color == null) return;
        setState(() => _ambientColor = color);
      }),
    );
  }

  Future<void> _openManageSongs() async {
    await Navigator.of(context).pushNamed(
      AppRouter.managePlaylistRoute,
      arguments: ManagePlaylistArgs(
        playlist: Playlist(
          id: widget.playlist.id,
          playlist: _playlistName,
          numOfSongs: _songs.length,
        ),
      ),
    );
    if (mounted) {
      await context.read<PlaylistsCubit>().queryPlaylistSongs(
        widget.playlist.id,
      );
    }
  }

  Future<void> _showRenameDialog() async {
    final l10n = AppLocalizations.of(context);
    final previousName = _playlistName;
    final name = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('renamePlaylist'),
      hintText: l10n.tr('playlistName'),
      initialValue: _playlistName,
      confirmLabel: l10n.tr('save'),
    );
    if (name == null || !mounted) return;
    setState(() => _playlistName = name);
    final ok = await context.read<PlaylistsCubit>().renamePlaylist(
      widget.playlist.id,
      name,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _playlistName = previousName);
      return;
    }
    AppSnackBar.show(
      context,
      '${AppLocalizations.of(context).tr('renamedTo')} "$name"',
    );
  }

  Future<void> _removeSong(SongModel song) async {
    final cubit = context.read<PlaylistsCubit>();
    final ok = await cubit.removeFromPlaylist(widget.playlist.id, song.id);
    if (!mounted || !ok) return;
    await cubit.queryPlaylistSongs(widget.playlist.id);
    if (mounted) {
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('removed')} "${song.title}"',
      );
    }
  }

  Future<bool> _removeSelectedSongs(List<SongModel> selected) async {
    final cubit = context.read<PlaylistsCubit>();
    var removedCount = 0;
    for (final song in selected) {
      final ok = await cubit.removeFromPlaylist(widget.playlist.id, song.id);
      if (ok) removedCount++;
    }
    if (!mounted) return false;
    if (removedCount > 0) {
      await cubit.queryPlaylistSongs(widget.playlist.id);
      if (mounted) {
        AppSnackBar.show(
          context,
          '${AppLocalizations.of(context).tr('removed')} ($removedCount)',
        );
      }
      return true;
    }
    return false;
  }

  Future<void> _exportPlaylist() async {
    if (_isExporting) return;
    _isExporting = true;
    try {
      final file = await M3uHelper.writeTempM3u(_playlistName, _songs);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: '$_playlistName.m3u',
        ),
      );
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          '${AppLocalizations.of(context).tr('couldNotExportPlaylist')}: $e',
          isError: true,
        );
      }
    } finally {
      _isExporting = false;
    }
  }

  Widget _buildCoverMosaic(List<SongModel> songs, ColorScheme colorScheme) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final uniqueSongs = <SongModel>[];
    final seenAlbums = <int>{};
    for (final s in songs) {
      final key = s.albumId ?? s.id;
      if (seenAlbums.add(key)) {
        uniqueSongs.add(s);
        if (uniqueSongs.length == 4) break;
      }
    }

    const size = 168.0;
    final accent = _ambientColor ?? colorScheme.primary;

    Widget content;
    if (uniqueSongs.length >= 4) {
      content = ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: GridView.count(
          crossAxisCount: 2,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: uniqueSongs
              .map(
                (s) => CachedArtwork(
                  id: s.albumId ?? 0,
                  type: ArtworkKind.album,
                  fallbackAudioId: s.id,
                  size: size / 2,
                  decodeSize: 256,
                  borderRadius: 0,
                ),
              )
              .toList(),
        ),
      );
    } else if (uniqueSongs.isNotEmpty) {
      final first = uniqueSongs.first;
      content = CachedArtwork(
        id: first.albumId ?? 0,
        type: ArtworkKind.album,
        fallbackAudioId: first.id,
        size: size,
        decodeSize: 512,
        borderRadius: 20,
        placeholderIcon: Icons.playlist_play_rounded,
      );
    } else {
      content = Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: accent.withValues(alpha: 0.16),
        ),
        child: Icon(Icons.playlist_play_rounded, size: 64, color: accent),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: (_ambientColor ?? Colors.black).withValues(
              alpha: _ambientColor != null
                  ? (isDark ? 0.36 : 0.22)
                  : (isDark ? 0.42 : 0.14),
            ),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: content,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return BlocConsumer<PlaylistsCubit, PlaylistsState>(
      listener: (context, state) {
        if (state is PlaylistsSongsLoaded &&
            (state.playlistId == null ||
                state.playlistId == widget.playlist.id)) {
          _songs = state.songs;
          _resolveAmbientColor(state.songs);
        } else if (state is PlaylistsError) {
          AppSnackBar.show(context, state.message, isError: true);
        }
      },
      builder: (context, state) {
        final isMatchingSongs =
            state is PlaylistsSongsLoaded &&
            (state.playlistId == null ||
                state.playlistId == widget.playlist.id);
        final songs = isMatchingSongs ? state.songs : _songs;
        if (songs.isNotEmpty) {
          _resolveAmbientColor(songs);
        }
        final runtime = formatTotalRuntime(songs);
        final subtitleParts = <String>[
          '${songs.length} ${l10n.tr(songs.length == 1 ? 'songSingular' : 'songPlural')}',
          if (runtime.isNotEmpty) runtime,
        ];

        return SmartCollectionScaffold(
          title: _playlistName,
          icon: Icons.playlist_play_rounded,
          accentColor: _ambientColor,
          songs: songs,
          isLoading: state is PlaylistsLoading && songs.isEmpty,
          emptyTitle: l10n.tr('playlistEmpty'),
          emptySubtitle: l10n.tr('playlistEmptySub'),
          emptyAction: FilledButton.icon(
            onPressed: _openManageSongs,
            icon: const Icon(Icons.add_rounded),
            label: Text(l10n.tr('addSongs')),
          ),
          collapseOffset: 175,
          actions: [
            if (songs.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: _exportPlaylist,
                tooltip: l10n.tr('exportM3u'),
              ),
            IconButton(
              icon: const Icon(Icons.playlist_add_rounded),
              onPressed: _openManageSongs,
              tooltip: l10n.tr('addSongs'),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: _showRenameDialog,
              tooltip: l10n.tr('renamePlaylist'),
            ),
          ],
          onRefresh: () => context.read<PlaylistsCubit>().queryPlaylistSongs(
            widget.playlist.id,
          ),
          onBulkRemoveFromPlaylist: _removeSelectedSongs,
          customHeader: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
            child: Column(
              children: [
                _buildCoverMosaic(songs, colorScheme),
                const SizedBox(height: 14),
                MarqueeText(
                  _playlistName,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitleParts.join(' • '),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.onSurface.withValues(alpha: 0.64),
                  ),
                ),
                const SizedBox(height: 14),
                PlayShuffleBar(songs: songs, playLabel: l10n.tr('play')),
              ],
            ),
          ),
          itemBuilder: (context, song, _) => SongListTile(
            song: song,
            songs: songs,
            onRemoveFromPlaylist: () => _removeSong(song),
          ),
        );
      },
    );
  }
}
