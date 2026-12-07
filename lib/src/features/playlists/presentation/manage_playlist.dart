import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/layout/empty_state_view.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/core/shared/layout/themed_scaffold.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class ManagePlaylist extends StatefulWidget {
  const ManagePlaylist({super.key, required this.playlist});

  final Playlist playlist;

  @override
  State<ManagePlaylist> createState() => _ManagePlaylistState();
}

class _ManagePlaylistState extends State<ManagePlaylist> {
  final Set<int> _selectedSongIds = {};
  final Set<int> _existingSongIds = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadExistingSongs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadExistingSongs() async {
    final cubit = context.read<PlaylistsCubit>();
    final songs = await cubit.queryPlaylistSongs(widget.playlist.id);
    if (!mounted) return;

    _existingSongIds
      ..clear()
      ..addAll(songs.map((s) => s.id));
    _selectedSongIds
      ..clear()
      ..addAll(_existingSongIds);
    setState(() => _isLoading = false);
  }

  List<SongModel> _filterSongs(List<SongModel> songs) {
    if (_searchQuery.isEmpty) return songs;
    final query = _searchQuery.toLowerCase();
    return songs.where((song) {
      return song.title.toLowerCase().contains(query) ||
          (song.artist ?? 'Unknown').toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _saveChanges(List<SongModel> allSongs) async {
    setState(() => _isSaving = true);
    final cubit = context.read<PlaylistsCubit>();

    final toAdd = _selectedSongIds.difference(_existingSongIds);
    final toRemove = _existingSongIds.difference(_selectedSongIds);

    final byId = {for (final s in allSongs) s.id: s};
    var allSucceeded = true;
    for (final id in toAdd) {
      final song = byId[id];
      if (song != null) {
        final ok = await cubit.addToPlaylist(widget.playlist.id, song);
        if (!ok) allSucceeded = false;
      }
    }
    for (final id in toRemove) {
      final ok = await cubit.removeFromPlaylist(widget.playlist.id, id);
      if (!ok) allSucceeded = false;
    }

    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!allSucceeded) return;
    AppSnackBar.show(
      context,
      '${AppLocalizations.of(context).tr('updated')} "${widget.playlist.playlist}"',
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<HomeBloc, HomeState>(
      builder: (context, homeState) {
        final allSongs = homeState.songs;
        final filteredSongs = _filterSongs(allSongs);

        return ThemedScaffold(
          title: widget.playlist.playlist,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: _isLoading || _isSaving
                    ? null
                    : () => _saveChanges(allSongs),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _isSaving
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.onPrimary,
                        ),
                      )
                    : Text(AppLocalizations.of(context).tr('save')),
              ),
            ),
          ],
          body: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) =>
                            setState(() => _searchQuery = value.trim()),
                        decoration: InputDecoration(
                          hintText:
                              AppLocalizations.of(context).tr('filterSongs'),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.05),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${_selectedSongIds.length} ${AppLocalizations.of(context).tr('selected')}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                final allVisibleSelected = filteredSongs.every(
                                  (s) => _selectedSongIds.contains(s.id),
                                );
                                if (allVisibleSelected) {
                                  for (final s in filteredSongs) {
                                    _selectedSongIds.remove(s.id);
                                  }
                                } else {
                                  for (final s in filteredSongs) {
                                    _selectedSongIds.add(s.id);
                                  }
                                }
                              });
                            },
                            child: Text(
                              AppLocalizations.of(context).tr('toggleAll'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: filteredSongs.isEmpty
                          ? EmptyStateView(
                              icon: Icons.music_off_rounded,
                              title: AppLocalizations.of(
                                context,
                              ).tr('noMatchingSongs'),
                            )
                          : ListView.builder(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 24),
                              itemCount: filteredSongs.length,
                              itemBuilder: (context, index) {
                                final song = filteredSongs[index];
                                final selected = _selectedSongIds.contains(
                                  song.id,
                                );
                                return SongListTile(
                                  song: song,
                                  songs: filteredSongs,
                                  isSelectionMode: true,
                                  isSelected: selected,
                                  onSelectionChanged: (_) {
                                    setState(() {
                                      if (!_selectedSongIds.add(song.id)) {
                                        _selectedSongIds.remove(song.id);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
