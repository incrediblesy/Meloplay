import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/helpers/m3u_helper.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:meloplay/src/core/shared/app_dialog.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class PlaylistDetailsPage extends StatefulWidget {
  const PlaylistDetailsPage({super.key, required this.playlist});

  final Playlist playlist;

  @override
  State<PlaylistDetailsPage> createState() => _PlaylistDetailsPageState();
}

class _PlaylistDetailsPageState extends State<PlaylistDetailsPage> {
  List<SongModel> _songs = [];
  late String _playlistName;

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

  Future<void> _openManageSongs() async {
    await Navigator.of(context).pushNamed(
      AppRouter.managePlaylistRoute,
      arguments: ManagePlaylistArgs(playlist: widget.playlist),
    );
    if (mounted) {
      await context.read<PlaylistsCubit>().queryPlaylistSongs(
        widget.playlist.id,
      );
    }
  }

  Future<void> _showRenameDialog() async {
    final l10n = AppLocalizations.of(context);
    final name = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('renamePlaylist'),
      hintText: l10n.tr('playlistName'),
      initialValue: _playlistName,
      confirmLabel: l10n.tr('save'),
    );
    if (name == null || !mounted) return;
    setState(() => _playlistName = name);
    await context.read<PlaylistsCubit>().renamePlaylist(
      widget.playlist.id,
      name,
    );
    if (mounted) {
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('renamedTo')} "$name"',
      );
    }
  }

  Future<void> _removeSong(SongModel song) async {
    final cubit = context.read<PlaylistsCubit>();
    await cubit.removeFromPlaylist(widget.playlist.id, song.id);
    if (!mounted) return;
    await cubit.queryPlaylistSongs(widget.playlist.id);
    if (mounted) {
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('removed')} "${song.title}"',
      );
    }
  }

  Future<void> _exportPlaylist() async {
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ThemedScaffold(
      title: _playlistName,
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      actions: [
        if (_songs.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: _exportPlaylist,
            tooltip: AppLocalizations.of(context).tr('exportM3u'),
          ),
        IconButton(
          icon: const Icon(Icons.playlist_add_rounded),
          onPressed: _openManageSongs,
          tooltip: AppLocalizations.of(context).tr('addSongs'),
        ),
        IconButton(
          icon: const Icon(Icons.edit_outlined),
          onPressed: _showRenameDialog,
          tooltip: AppLocalizations.of(context).tr('renamePlaylist'),
        ),
      ],
      body: BlocConsumer<PlaylistsCubit, PlaylistsState>(
        listener: (context, state) {
          if (state is PlaylistsSongsLoaded) {
            _songs = state.songs;
          } else if (state is PlaylistsError) {
            AppSnackBar.show(context, state.message, isError: true);
          }
        },
        builder: (context, state) {
          if (state is PlaylistsLoading && _songs.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          final songs = state is PlaylistsSongsLoaded ? state.songs : _songs;

          if (songs.isEmpty) {
            final l10n = AppLocalizations.of(context);
            return EmptyStateView(
              icon: Icons.playlist_play_rounded,
              title: l10n.tr('playlistEmpty'),
              subtitle: l10n.tr('playlistEmptySub'),
              action: FilledButton.icon(
                onPressed: _openManageSongs,
                icon: const Icon(Icons.add_rounded),
                label: Text(l10n.tr('addSongs')),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              await context.read<PlaylistsCubit>().queryPlaylistSongs(
                widget.playlist.id,
              );
            },
            child: CustomScrollView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${songs.length} ${songs.length == 1 ? 'song' : 'songs'}',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.65,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        PlayShuffleBar(songs: songs),
                      ],
                    ),
                  ),
                ),
                SliverFixedExtentList(
                  itemExtent: AppSizing.songListExtent,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => RepaintBoundary(
                      child: SongListTile(
                        song: songs[index],
                        songs: songs,
                        onRemoveFromPlaylist: () => _removeSong(songs[index]),
                      ),
                    ),
                    childCount: songs.length,
                    addAutomaticKeepAlives: false,
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: AppSizing.bottomBarClearance)),
              ],
            ),
          );
        },
      ),
    );
  }
}
