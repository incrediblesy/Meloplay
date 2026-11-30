import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/app_dialog.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/home/presentation/widgets/alphabet_scrubber.dart';
import 'package:meloplay/src/features/home/presentation/widgets/jump_back_in_strip.dart';
import 'package:meloplay/src/features/home/presentation/widgets/sort_bottom_sheet.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/bloc/recents/recents_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

class SongsView extends StatefulWidget {
  const SongsView({super.key});

  @override
  State<SongsView> createState() => _SongsViewState();
}

class _SongsViewState extends State<SongsView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const double _itemExtent = 70;
  static const double _headerApproxHeight = 136;

  final ScrollController _scrollController = ScrollController();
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
    final recentsBloc = context.read<RecentsBloc>();
    if (recentsBloc.state is RecentsInitial) {
      recentsBloc.add(FetchRecents());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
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
    final playlists = state is PlaylistsLoaded ? state.playlists : [];

    await showAppBottomSheet<void>(
      context: context,
      title: 'Add ${selected.length} ${selected.length == 1 ? 'Song' : 'Songs'}',
      subtitle: 'Choose a playlist',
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
    final songBloc = context.read<SongBloc>();
    for (final song in selected) {
      playerBloc.add(PlayerRemoveSongById(song.id));
      songBloc.add(DeleteSong(song));
    }
    context.read<HomeBloc>().add(GetSongsEvent());
    AppSnackBar.show(context, 'Deleted ${selected.length} songs');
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

    final recentsState = context.read<RecentsBloc>().state;
    final hasJumpBackIn =
        !_isSelectionMode &&
        recentsState is RecentsLoaded &&
        recentsState.songs.isNotEmpty;
    final headerHeight = _headerApproxHeight + (hasJumpBackIn ? 174.0 : 0.0);

    final targetOffset = (headerHeight + index * _itemExtent).clamp(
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
        final isSortedByTitle = state.sortType == SongSortType.TITLE.index;
        final showScrubber =
            songs.length >= 20 && !_isSelectionMode && isSortedByTitle;

        return Stack(
          children: [
            RefreshIndicator(
              onRefresh: () async {
                context.read<HomeBloc>().add(GetSongsEvent());
              },
              child: CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  const SliverToBoxAdapter(child: SizedBox(height: 10)),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: _isSelectionMode
                          ? _buildSelectionBar(songs, colorScheme)
                          : _buildHeaderRow(songs, colorScheme),
                    ),
                  ),
                  if (!_isSelectionMode) ...[
                    const SliverToBoxAdapter(child: SizedBox(height: 12)),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: PlayShuffleBar(songs: songs),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: BlocBuilder<RecentsBloc, RecentsState>(
                        builder: (context, recentsState) {
                          if (recentsState is! RecentsLoaded ||
                              recentsState.songs.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return JumpBackInStrip(
                            songs: recentsState.songs.take(8).toList(),
                          );
                        },
                      ),
                    ),
                  ],
                  const SliverToBoxAdapter(child: SizedBox(height: 12)),
                  SliverFixedExtentList(
                    itemExtent: _itemExtent,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final song = songs[index];
                        return RepaintBoundary(
                          child: GestureDetector(
                            onLongPress: _isSelectionMode
                                ? null
                                : () => _toggleSelectionMode(
                                    initialSongId: song.id,
                                  ),
                            child: SongListTile(
                              song: song,
                              songs: songs,
                              isSelectionMode: _isSelectionMode,
                              isSelected: _selectedIds.contains(song.id),
                              onSelectionChanged: (_) =>
                                  _toggleSongSelection(song.id),
                            ),
                          ),
                        );
                      },
                      childCount: songs.length,
                      addAutomaticKeepAlives: false,
                      addRepaintBoundaries: true,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              ),
            ),
            if (showScrubber)
              Positioned(
                right: 2,
                top: 90,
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
  }

  Widget _buildHeaderRow(List<SongModel> songs, ColorScheme colorScheme) {
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${songs.length} ${songs.length == 1 ? l10n.tr('songSingular') : l10n.tr('songPlural')}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.onSurface,
                ),
              ),
              Text(
                _statsText(songs, l10n),
                style: TextStyle(
                  fontSize: 12.5,
                  color: colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _toggleSelectionMode,
          icon: const Icon(Icons.checklist_rounded, size: 22),
          tooltip: AppLocalizations.of(context).tr('select'),
        ),
        IconButton(
          onPressed: () => showSortSongsSheet(context),
          icon: const Icon(Icons.sort_rounded, size: 22),
          tooltip: AppLocalizations.of(context).tr('sortSongs'),
        ),
      ],
    );
  }

  Widget _buildSelectionBar(List<SongModel> songs, ColorScheme colorScheme) {
    final allSelected = _selectedIds.length == songs.length;
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _toggleSelectionMode,
            icon: const Icon(Icons.close_rounded, size: 20),
            tooltip: l10n.tr('cancel'),
            visualDensity: VisualDensity.compact,
          ),
          Expanded(
            child: Text(
              '${_selectedIds.length} ${l10n.tr('selected')}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                if (allSelected) {
                  _selectedIds.clear();
                } else {
                  _selectedIds.addAll(songs.map((s) => s.id));
                }
              });
            },
            child: Text(allSelected ? l10n.tr('none') : l10n.tr('all')),
          ),
          IconButton(
            onPressed: _selectedIds.isEmpty
                ? null
                : () => _addSelectedToPlaylist(songs),
            icon: const Icon(Icons.playlist_add_rounded, size: 22),
            tooltip: l10n.tr('addToPlaylist'),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: _selectedIds.isEmpty
                ? null
                : () => _addSelectedToQueue(songs),
            icon: const Icon(Icons.queue_music_rounded, size: 21),
            tooltip: l10n.tr('addToQueue'),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: _selectedIds.isEmpty
                ? null
                : () => _deleteSelectedSongs(songs),
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 21,
              color: _selectedIds.isEmpty ? null : colorScheme.error,
            ),
            tooltip: AppLocalizations.of(context).tr('delete'),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
