import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/shared/layout/empty_state_view.dart';
import 'package:meloplay/src/core/shared/layout/library_section_bar.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/core/shared/songs/song_selection_bar.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/home/presentation/widgets/alphabet_scrubber.dart';
import 'package:meloplay/src/features/home/presentation/widgets/sort_bottom_sheet.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class SongsView extends StatefulWidget {
  const SongsView({super.key, this.scrollController, this.isActiveTab = true});

  final ScrollController? scrollController;
  final bool isActiveTab;

  @override
  State<SongsView> createState() => _SongsViewState();
}

class _SongsViewState extends State<SongsView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  static const double _baseItemExtent = 68;
  static const double _headerApproxHeight = 52;

  final GlobalKey _headerKey = GlobalKey();
  ScrollController? _ownedScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ??
      (_ownedScrollController ??= ScrollController());
  final Set<int> _selectedIds = {};
  bool _isSelectionMode = false;
  bool _isBulkBusy = false;
  String? _activeLetter;

  Duration _cachedTotalDuration = Duration.zero;
  List<SongModel>? _cachedSongsRef;
  List<String> _cachedScrubberLetters = AlphabetScrubber.defaultLetters;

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

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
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

  List<SongModel> _selectedSongs(List<SongModel> allSongs) =>
      allSongs.where((s) => _selectedIds.contains(s.id)).toList();

  void _playSelectedNext(List<SongModel> allSongs) {
    final selected = _selectedSongs(allSongs);
    if (selected.isEmpty) return;
    SongBulkActions.playNext(context, selected);
    _exitSelectionMode();
  }

  void _addSelectedToQueue(List<SongModel> allSongs) {
    final selected = _selectedSongs(allSongs);
    if (selected.isEmpty) return;
    SongBulkActions.addToQueue(context, selected);
    _exitSelectionMode();
  }

  Future<void> _addSelectedToPlaylist(List<SongModel> allSongs) async {
    if (_isBulkBusy) return;
    final selected = _selectedSongs(allSongs);
    if (selected.isEmpty) return;
    setState(() => _isBulkBusy = true);
    try {
      final added = await SongBulkActions.addToPlaylist(context, selected);
      if (mounted && added) {
        _exitSelectionMode();
      }
    } finally {
      if (mounted) setState(() => _isBulkBusy = false);
    }
  }

  Future<void> _shareSelectedSongs(List<SongModel> allSongs) async {
    if (_isBulkBusy) return;
    final selected = _selectedSongs(allSongs);
    if (selected.isEmpty) return;
    setState(() => _isBulkBusy = true);
    try {
      final shared = await SongBulkActions.shareSongs(context, selected);
      if (mounted && shared) {
        _exitSelectionMode();
      }
    } finally {
      if (mounted) setState(() => _isBulkBusy = false);
    }
  }

  Future<void> _deleteSelectedSongs(List<SongModel> allSongs) async {
    if (_isBulkBusy) return;
    final selected = _selectedSongs(allSongs);
    if (selected.isEmpty) return;
    setState(() => _isBulkBusy = true);
    try {
      final deleted = await SongBulkActions.deleteSongs(context, selected);
      if (mounted && deleted > 0) {
        _exitSelectionMode();
      }
    } finally {
      if (mounted) setState(() => _isBulkBusy = false);
    }
  }

  void _jumpToLetter(
    String letter,
    List<SongModel> songs, {
    required int crossAxisCount,
    required double itemExtent,
  }) {
    final index = songs.indexWhere(
      (song) => AlphabetScrubber.indexKeyFor(song.title) == letter,
    );
    if (index == -1 || !_scrollController.hasClients) return;

    final measuredHeader =
        (_headerKey.currentContext?.findRenderObject() as RenderBox?)
            ?.size
            .height ??
        _headerApproxHeight;
    final rowIndex = index ~/ crossAxisCount;
    final targetOffset = (measuredHeader + 8 + rowIndex * itemExtent).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.jumpTo(targetOffset);
  }

  void _syncSongsCache(List<SongModel> songs) {
    if (identical(_cachedSongsRef, songs)) return;
    _cachedSongsRef = songs;
    _cachedTotalDuration = songs.fold<Duration>(
      Duration.zero,
      (sum, s) => sum + Duration(milliseconds: s.duration ?? 0),
    );
    _cachedScrubberLetters = AlphabetScrubber.buildLettersForTitles(
      songs.map((s) => s.title),
    );
  }

  String _statsText(List<SongModel> songs, AppLocalizations l10n) {
    _syncSongsCache(songs);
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
          if (state.error != null) {
            return EmptyStateView(
              icon: Icons.error_outline_rounded,
              title: l10n.tr('error'),
              subtitle: state.error!,
              action: FilledButton.icon(
                onPressed: () => context.read<HomeBloc>().add(GetSongsEvent()),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(l10n.tr('retry')),
              ),
            );
          }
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
        _syncSongsCache(songs);
        var densityLevel = DensityLevel.comfortable;
        try {
          densityLevel = context.select<ThemeBloc, DensityLevel>(
            (bloc) => bloc.state.densityLevel,
          );
        } catch (_) {
          densityLevel = DensityLevel.comfortable;
        }
        final densityExtent = switch (densityLevel) {
          DensityLevel.compact => 60.0,
          DensityLevel.comfortable => _baseItemExtent,
          DensityLevel.spacious => 82.0,
        };
        final itemExtent = MediaQuery.textScalerOf(context)
            .scale(densityExtent)
            .clamp(densityExtent, 116.0);
        final isSortedByTitle = state.sortType == SongSortField.title.index;
        final isAscending =
            !sl.isRegistered<AppStorage>() ||
            sl<AppStorage>().getValue<int>(
                  HiveBox.songOrderTypeKey,
                  defaultValue: SortOrder.ascending.index,
                ) ==
                SortOrder.ascending.index;
        final showScrubber =
            songs.length >= 20 &&
            !_isSelectionMode &&
            isSortedByTitle &&
            isAscending;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final crossAxisCount = isWide ? 2 : 1;
            final showActiveScrubber =
                showScrubber && constraints.maxHeight >= 360;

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

            final activeSelectedCount = _isSelectionMode
                ? songs.where((s) => _selectedIds.contains(s.id)).length
                : 0;
            final allSelected =
                songs.isNotEmpty && activeSelectedCount == songs.length;

            return PopScope(
              canPop: !(_isSelectionMode && widget.isActiveTab),
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop && _isSelectionMode && widget.isActiveTab) {
                  _exitSelectionMode();
                }
              },
              child: Column(
                children: [
                  if (_isSelectionMode)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
                      child: SongSelectionHeaderBar(
                        selectedCount: activeSelectedCount,
                        allSelected: allSelected,
                        onClose: _exitSelectionMode,
                        onToggleSelectAll: () {
                          setState(() {
                            if (allSelected) {
                              _selectedIds.clear();
                            } else {
                              _selectedIds
                                ..clear()
                                ..addAll(songs.map((s) => s.id));
                            }
                          });
                        },
                      ),
                    ),
                  Expanded(
                    child: Stack(
                      children: [
                        RefreshIndicator(
                          onRefresh: () async {
                            final bloc = context.read<HomeBloc>();
                            bloc.add(GetSongsEvent());
                            await bloc.stream
                                .firstWhere((s) => !s.isLoading)
                                .timeout(
                                  const Duration(seconds: 5),
                                  onTimeout: () => bloc.state,
                                );
                          },
                          child: CustomScrollView(
                            controller: _scrollController,
                            scrollCacheExtent: const ScrollCacheExtent.pixels(
                              600,
                            ),
                            physics: const AlwaysScrollableScrollPhysics(),
                            slivers: [
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 4),
                              ),
                              if (!_isSelectionMode)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    key: _headerKey,
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      12,
                                      4,
                                    ),
                                    child: _buildHeaderRow(
                                      songs,
                                      state.sortType,
                                      colorScheme,
                                    ),
                                  ),
                                ),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 4),
                              ),
                              if (isWide)
                                SliverPadding(
                                  padding: EdgeInsets.only(
                                    left: 8,
                                    right: showActiveScrubber ? 28 : 8,
                                  ),
                                  sliver: SliverGrid(
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: crossAxisCount,
                                          mainAxisExtent: itemExtent,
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
                                SliverPadding(
                                  padding: EdgeInsets.only(
                                    right: showActiveScrubber ? 26 : 0,
                                  ),
                                  sliver: SliverFixedExtentList(
                                    itemExtent: itemExtent,
                                    delegate: SliverChildBuilderDelegate(
                                      buildSongItem,
                                      childCount: songs.length,
                                      addAutomaticKeepAlives: false,
                                      addRepaintBoundaries: true,
                                    ),
                                  ),
                                ),
                              SliverToBoxAdapter(
                                child: SizedBox(
                                  height: _isSelectionMode ? 96 : 24,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (showActiveScrubber)
                          Positioned(
                            right: 2,
                            top: 52,
                            bottom: 16,
                            child: AlphabetScrubber(
                              letters: _cachedScrubberLetters,
                              activeLetter: _activeLetter,
                              onLetterChanged: (letter) {
                                if (letter != null && letter != _activeLetter) {
                                  HapticFeedback.selectionClick();
                                  _jumpToLetter(
                                    letter,
                                    songs,
                                    crossAxisCount: crossAxisCount,
                                    itemExtent: itemExtent,
                                  );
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
                                        color: Colors.black.withValues(
                                          alpha: 0.35,
                                        ),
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
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 12,
                          child: IgnorePointer(
                            ignoring: !_isSelectionMode,
                            child: AnimatedSlide(
                              offset: _isSelectionMode
                                  ? Offset.zero
                                  : const Offset(0, 1.4),
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              child: AnimatedOpacity(
                                opacity: _isSelectionMode ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 180),
                                child: SongSelectionActionBar(
                                  hasSelection: activeSelectedCount > 0,
                                  isBusy: _isBulkBusy,
                                  onPlayNext: () => _playSelectedNext(songs),
                                  onAddToQueue: () =>
                                      _addSelectedToQueue(songs),
                                  onAddToPlaylist: () =>
                                      unawaited(_addSelectedToPlaylist(songs)),
                                  onShare: () =>
                                      unawaited(_shareSelectedSongs(songs)),
                                  onDelete: () =>
                                      unawaited(_deleteSelectedSongs(songs)),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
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
        SortPillButton(
          label: sortLabel,
          icon: isDescending
              ? Icons.arrow_downward_rounded
              : Icons.arrow_upward_rounded,
          maxLabelWidth: 112,
          onTap: () => showSortSongsSheet(context),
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
                width: 38,
                height: 38,
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 20,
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
                final idx =
                    DateTime.now().millisecondsSinceEpoch % songs.length;
                context.read<PlayerBloc>().add(const PlayerSetShuffle(true));
                context.read<PlayerBloc>().add(
                  PlayerLoadPlaylist(
                    mediaItem: songs[idx].toMediaItem(),
                    playlist: songs,
                  ),
                );
              },
              child: SizedBox(
                width: 38,
                height: 38,
                child: Icon(
                  Icons.shuffle_rounded,
                  size: 17,
                  color: colorScheme.onSurface.withValues(alpha: 0.82),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
