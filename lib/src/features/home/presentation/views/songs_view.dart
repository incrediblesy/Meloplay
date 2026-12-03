import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
import 'package:meloplay/src/core/shared/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/app_dialog.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/home/presentation/widgets/alphabet_scrubber.dart';
import 'package:meloplay/src/features/home/presentation/widgets/sort_bottom_sheet.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class SongsView extends StatefulWidget {
  const SongsView({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  State<SongsView> createState() => _SongsViewState();
}

class _SongsViewState extends State<SongsView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const double _itemExtent = 68;
  static const double _headerApproxHeight = 52;

  ScrollController? _ownedScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ?? (_ownedScrollController ??= ScrollController());
  final Set<int> _selectedIds = {};
  bool _isSelectionMode = false;
  String? _activeLetter;

  Duration _cachedTotalDuration = Duration.zero;
  int _cachedSongCount = -1;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<HomeBloc>();
    if (bloc.state.songs.isEmpty && !bloc.state.isLoading) {
      bloc.add(GetSongsEvent());
    }
  }

  @override
  void dispose() {
    _ownedScrollController?.dispose();
    super.dispose();
  }

  void _toggleSelectionMode({int? initialSongId}) {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      _selectedIds.clear();
      if (_isSelectionMode && initialSongId != null) {
        _selectedIds.add(initialSongId);
      }
    });
  }

  void _toggleSongSelection(int songId) {
    setState(() {
      if (!_selectedIds.add(songId)) {
        _selectedIds.remove(songId);
      }
    });
  }

  void _playSelectedNext(List<SongModel> allSongs) {
    final selected = allSongs.where((s) => _selectedIds.contains(s.id)).toList();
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
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  void _addSelectedToQueue(List<SongModel> allSongs) {
    final selected = allSongs.where((s) => _selectedIds.contains(s.id)).toList();
    if (selected.isEmpty) return;

    final bloc = context.read<PlayerBloc>();
    for (final song in selected) {
      bloc.add(PlayerAddToQueue(song));
    }
    AppSnackBar.show(
      context,
      'Added ${selected.length} ${selected.length == 1 ? 'song' : 'songs'} to queue',
    );
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _addSelectedToPlaylist(List<SongModel> allSongs) async {
    final selected = allSongs.where((s) => _selectedIds.contains(s.id)).toList();
    if (selected.isEmpty) return;

    final cubit = context.read<PlaylistsCubit>();
    await cubit.queryPlaylists();
    if (!mounted) return;

    final state = cubit.state;
    final playlists = state is PlaylistsLoaded
        ? state.playlists
        : const <Never>[];

    await showAppBottomSheet<void>(
      context: context,
      title: 'Add ${selected.length} ${selected.length == 1 ? 'Song' : 'Songs'}',
      subtitle: AppLocalizations.of(context).tr('choosePlaylist'),
      builder: (sheetContext) {
        if (playlists.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(AppLocalizations.of(sheetContext).tr('noPlaylists')),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    final l10n = AppLocalizations.of(context);
                    final name = await showAppTextInputDialog(
                      context: context,
                      title: l10n.tr('newPlaylist'),
                      hintText: l10n.tr('playlistName'),
                      confirmLabel: l10n.tr('create'),
                    );
                    if (name == null || !mounted) return;
                    await cubit.createPlaylist(name);
                    await cubit.queryPlaylists();
                    final updated = cubit.state;
                    if (updated is PlaylistsLoaded &&
                        updated.playlists.isNotEmpty) {
                      for (final song in selected) {
                        await cubit.addToPlaylist(
                          updated.playlists.first.id,
                          song,
                        );
                      }
                      if (mounted) {
                        AppSnackBar.show(
                          context,
                          'Added ${selected.length} songs to "$name"',
                        );
                        setState(() {
                          _isSelectionMode = false;
                          _selectedIds.clear();
                        });
                      }
                    }
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    AppLocalizations.of(sheetContext).tr('createPlaylist'),
                  ),
                ),
              ],
            ),
          );
        }

        return ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: playlists.length,
            itemBuilder: (_, index) {
              final playlist = playlists[index];
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: const Icon(Icons.playlist_play_rounded),
                title: Text(playlist.playlist),
                subtitle: Text(
                  '${playlist.numOfSongs} ${AppLocalizations.of(sheetContext).tr(playlist.numOfSongs == 1 ? 'songSingular' : 'songPlural')}',
                ),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  for (final song in selected) {
                    await cubit.addToPlaylist(playlist.id, song);
                  }
                  if (mounted) {
                    AppSnackBar.show(
                      context,
                      'Added ${selected.length} songs to "${playlist.playlist}"',
                    );
                    setState(() {
                      _isSelectionMode = false;
                      _selectedIds.clear();
                    });
                  }
                },
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _deleteSelectedSongs(List<SongModel> allSongs) async {
    final selected = allSongs.where((s) => _selectedIds.contains(s.id)).toList();
    if (selected.isEmpty) return;

    final confirmed = await showAppConfirmDialog(
      context: context,
      title: 'Delete ${selected.length} ${selected.length == 1 ? 'Song' : 'Songs'}',
      message: 'Delete selected audio files from your device? This cannot be undone.',
      confirmLabel: AppLocalizations.of(context).tr('delete'),
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;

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
    if (!mounted) return;
    if (deletedCount > 0) {
      context.read<HomeBloc>().add(GetSongsEvent());
      AppSnackBar.show(context, 'Deleted $deletedCount songs');
    }
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  void _jumpToLetter(String letter, List<SongModel> songs) {
    final index = songs.indexWhere((song) {
      final first = song.title.trim().isNotEmpty
          ? song.title.trim()[0].toUpperCase()
          : '#';
      if (letter == '#') {
        return !RegExp(r'[A-Z]').hasMatch(first);
      }
      return first == letter;
    });
    if (index == -1 || !_scrollController.hasClients) return;

    final targetOffset = (_headerApproxHeight + index * _itemExtent).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.jumpTo(targetOffset);
  }

  String _statsText(List<SongModel> songs, AppLocalizations l10n) {
    if (_cachedSongCount != songs.length) {
      _cachedSongCount = songs.length;
      _cachedTotalDuration = songs.fold<Duration>(
        Duration.zero,
        (sum, s) => sum + Duration(milliseconds: s.duration ?? 0),
      );
    }
    final h = _cachedTotalDuration.inHours;
    final m = _cachedTotalDuration.inMinutes.remainder(60);
    return h > 0
        ? '$h ${l10n.tr('hrShort')} $m ${l10n.tr('minShort')}'
        : '$m ${l10n.tr('minShort')}';
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<HomeBloc, HomeState>(
      buildWhen: (prev, curr) =>
          prev.songs != curr.songs ||
          prev.isLoading != curr.isLoading ||
          prev.sortType != curr.sortType ||
          prev.error != curr.error,
      builder: (context, state) {
        if (state.isLoading && state.songs.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.songs.isEmpty) {
          final l10n = AppLocalizations.of(context);
          return EmptyStateView(
            icon: Icons.music_note_rounded,
            title: l10n.tr('noSongs'),
            subtitle: l10n.tr('noSongsSub'),
            action: FilledButton.icon(
              onPressed: () => context.read<HomeBloc>().add(GetSongsEvent()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.tr('refresh')),
            ),
          );
        }

        final songs = state.songs;
        final isSortedByTitle = state.sortType == SongSortField.title.index;
        final showScrubber =
            songs.length >= 20 && !_isSelectionMode && isSortedByTitle;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final showWideScrubber = showScrubber && !isWide;

            Widget buildSongItem(BuildContext context, int index) {
              final song = songs[index];
              return RepaintBoundary(
                child: GestureDetector(
                  onLongPress: _isSelectionMode
                      ? null
                      : () => _toggleSelectionMode(initialSongId: song.id),
                  child: SongListTile(
                    song: song,
                    songs: songs,
                    isSelectionMode: _isSelectionMode,
                    isSelected: _selectedIds.contains(song.id),
                    onSelectionChanged: (_) => _toggleSongSelection(song.id),
                  ),
                ),
              );
            }

            return Stack(
              children: [
                RefreshIndicator(
                  onRefresh: () async {
                    context.read<HomeBloc>().add(GetSongsEvent());
                  },
                  child: CustomScrollView(
                    controller: _scrollController,
                    scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      const SliverToBoxAdapter(child: SizedBox(height: 4)),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                          child: _isSelectionMode
                              ? _buildSelectionBar(songs, colorScheme)
                              : _buildHeaderRow(
                                  songs,
                                  state.sortType,
                                  colorScheme,
                                ),
                        ),
                      ),
                      const SliverToBoxAdapter(child: SizedBox(height: 4)),
                      if (isWide)
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          sliver: SliverGrid(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  mainAxisExtent: _itemExtent,
                                  crossAxisSpacing: 8,
                                ),
                            delegate: SliverChildBuilderDelegate(
                              buildSongItem,
                              childCount: songs.length,
                              addAutomaticKeepAlives: false,
                              addRepaintBoundaries: true,
                            ),
                          ),
                        )
                      else
                        SliverFixedExtentList(
                          itemExtent: _itemExtent,
                          delegate: SliverChildBuilderDelegate(
                            buildSongItem,
                            childCount: songs.length,
                            addAutomaticKeepAlives: false,
                            addRepaintBoundaries: true,
                          ),
                        ),
                      const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                  ),
                ),
                if (showWideScrubber)
                  Positioned(
                    right: 2,
                    top: 52,
                    bottom: 16,
                    child: AlphabetScrubber(
                      activeLetter: _activeLetter,
                      onLetterChanged: (letter) {
                        if (letter != null && letter != _activeLetter) {
                          HapticFeedback.selectionClick();
                          _jumpToLetter(letter, songs);
                        }
                        setState(() => _activeLetter = letter);
                      },
                    ),
                  ),
                Center(
                  child: IgnorePointer(
                    child: AnimatedScale(
                      scale: _activeLetter != null ? 1.0 : 0.65,
                      duration: const Duration(milliseconds: 140),
                      curve: Curves.easeOutBack,
                      child: AnimatedOpacity(
                        opacity: _activeLetter != null ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 120),
                        child: Container(
                          width: 68,
                          height: 68,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.35),
                                blurRadius: 16,
                              ),
                            ],
                          ),
                          child: Text(
                            _activeLetter ?? '',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildHeaderRow(
    List<SongModel> songs,
    int sortType,
    ColorScheme colorScheme,
  ) {
    final l10n = AppLocalizations.of(context);
    final field = sortType >= 0 && sortType < SongSortField.values.length
        ? SongSortField.values[sortType]
        : SongSortField.title;
    final sortLabel = songSortFieldLabel(field, l10n);
    final isDescending =
        sl.isRegistered<AppStorage>() &&
        sl<AppStorage>().getValue<int>(
              HiveBox.songOrderTypeKey,
              defaultValue: SortOrder.ascending.index,
            ) ==
            SortOrder.descending.index;

    return Row(
      children: [
        Expanded(
          child: Text(
            '${songs.length} ${songs.length == 1 ? l10n.tr('songSingular') : l10n.tr('songPlural')} • ${_statsText(songs, l10n)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface.withValues(alpha: 0.72),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.48),
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              HapticFeedback.selectionClick();
              showSortSongsSheet(context);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isDescending
                        ? Icons.arrow_downward_rounded
                        : Icons.arrow_upward_rounded,
                    size: 14,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 4),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: Text(
                      sortLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: l10n.tr('playAll'),
          child: Material(
            color: colorScheme.primary.withValues(alpha: 0.14),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                context.read<PlayerBloc>().add(const PlayerSetShuffle(false));
                context.read<PlayerBloc>().add(
                  PlayerLoadPlaylist(
                    mediaItem: songs.first.toMediaItem(),
                    playlist: songs,
                  ),
                );
              },
              child: SizedBox(
                width: 32,
                height: 32,
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 19,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: l10n.tr('shuffle'),
          child: Material(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.48),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                final idx = DateTime.now().millisecondsSinceEpoch % songs.length;
                context.read<PlayerBloc>().add(const PlayerSetShuffle(true));
                context.read<PlayerBloc>().add(
                  PlayerLoadPlaylist(
                    mediaItem: songs[idx].toMediaItem(),
                    playlist: songs,
                  ),
                );
              },
              child: SizedBox(
                width: 32,
                height: 32,
                child: Icon(
                  Icons.shuffle_rounded,
                  size: 16,
                  color: colorScheme.onSurface.withValues(alpha: 0.82),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectionBar(List<SongModel> songs, ColorScheme colorScheme) {
    final allSelected = _selectedIds.length == songs.length;
    final l10n = AppLocalizations.of(context);
    final hasSelection = _selectedIds.isNotEmpty;

    Widget actionBtn({
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
      Color? color,
    }) {
      return IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 20, color: color),
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(6),
        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        children: [
          actionBtn(
            icon: Icons.close_rounded,
            tooltip: l10n.tr('cancel'),
            onPressed: _toggleSelectionMode,
          ),
          const SizedBox(width: 2),
          Expanded(
            child: Text(
              '${_selectedIds.length} ${l10n.tr('selected')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() {
                if (allSelected) {
                  _selectedIds.clear();
                } else {
                  _selectedIds.addAll(songs.map((s) => s.id));
                }
              });
            },
            child: Text(
              allSelected ? l10n.tr('none') : l10n.tr('all'),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ),
          actionBtn(
            icon: Icons.queue_play_next_rounded,
            tooltip: l10n.tr('playNext'),
            onPressed: hasSelection ? () => _playSelectedNext(songs) : null,
          ),
          actionBtn(
            icon: Icons.queue_music_rounded,
            tooltip: l10n.tr('addToQueue'),
            onPressed: hasSelection ? () => _addSelectedToQueue(songs) : null,
          ),
          actionBtn(
            icon: Icons.playlist_add_rounded,
            tooltip: l10n.tr('addToPlaylist'),
            onPressed:
                hasSelection ? () => _addSelectedToPlaylist(songs) : null,
          ),
          actionBtn(
            icon: Icons.delete_outline_rounded,
            tooltip: l10n.tr('delete'),
            color: hasSelection ? colorScheme.error : null,
            onPressed: hasSelection ? () => _deleteSelectedSongs(songs) : null,
          ),
        ],
      ),
    );
  }
}
