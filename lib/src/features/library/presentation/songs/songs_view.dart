import 'dart:async';

import 'package:meloplay/src/features/library/presentation/songs/songs_browse_header.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/app/widgets/layout/song_row_metrics.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/shared/presentation/songs/song_selection_bar.dart';
import 'package:meloplay/src/app/widgets/songs/song_bulk_actions.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/presentation/widgets/alphabet_scrubber.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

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

  static const double _listGap = 4;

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
  final Map<String, int> _firstSongByLetter = {};
  List<String> _cachedScrubberLetters = AlphabetScrubber.defaultLetters;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<LibraryBloc>();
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
    unawaited(SongBulkActions.playNext(context, selected));
    _exitSelectionMode();
  }

  void _addSelectedToQueue(List<SongModel> allSongs) {
    final selected = _selectedSongs(allSongs);
    if (selected.isEmpty) return;
    unawaited(SongBulkActions.addToQueue(context, selected));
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
    String letter, {
    required int crossAxisCount,
    required double itemExtent,
  }) {
    final index = _firstSongByLetter[letter];
    if (index == null || !_scrollController.hasClients) return;

    final measuredHeader =
        (_headerKey.currentContext?.findRenderObject() as RenderBox?)
            ?.size
            .height;
    if (measuredHeader == null) return;
    final rowIndex = index ~/ crossAxisCount;
    final targetOffset = (measuredHeader + 2 * _listGap + rowIndex * itemExtent)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.jumpTo(targetOffset);
  }

  void _syncSongsCache(List<SongModel> songs) {
    if (identical(_cachedSongsRef, songs)) return;
    _cachedSongsRef = songs;
    _cachedTotalDuration = songs.fold<Duration>(
      Duration.zero,
      (sum, s) => sum + Duration(milliseconds: s.duration ?? 0),
    );
    _firstSongByLetter.clear();
    for (var index = 0; index < songs.length; index++) {
      final letter = AlphabetScrubber.indexKeyFor(songs[index].title);
      _firstSongByLetter.putIfAbsent(letter, () => index);
    }
    _cachedScrubberLetters = _firstSongByLetter.keys.toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<LibraryBloc, LibraryState>(
      buildWhen: (prev, curr) =>
          prev.songs != curr.songs ||
          prev.isLoading != curr.isLoading ||
          prev.sortType != curr.sortType ||
          prev.sortOrder != curr.sortOrder ||
          prev.error != curr.error,
      builder: (context, state) {
        if (state.isLoading && state.songs.isEmpty) {
          return const AppLoadingView();
        }

        if (state.songs.isEmpty) {
          final l10n = AppLocalizations.of(context);
          if (state.error != null) {
            return EmptyStateView(
              icon: Icons.error_outline_rounded,
              title: l10n.tr('error'),
              subtitle: l10n.tr(state.error!),
              action: FilledButton.icon(
                onPressed: () =>
                    context.read<LibraryBloc>().add(GetSongsEvent()),
                icon: const Icon(Icons.refresh_rounded, size: AppSizing.size18),
                label: Text(l10n.tr('retry')),
              ),
            );
          }
          return EmptyStateView(
            icon: Icons.music_note_rounded,
            title: l10n.tr('noSongs'),
            subtitle: l10n.tr('noSongsSub'),
            action: FilledButton.icon(
              onPressed: () => context.read<LibraryBloc>().add(GetSongsEvent()),
              icon: const Icon(Icons.refresh_rounded, size: AppSizing.size18),
              label: Text(l10n.tr('refresh')),
            ),
          );
        }

        final songs = state.songs;
        final reduceMotion = MediaQuery.disableAnimationsOf(context);
        _syncSongsCache(songs);
        final itemExtent = SongRowMetrics.extent(context);
        final isSortedByTitle = state.sortType == SongSortField.title.index;
        final showScrubber =
            songs.length >= 20 && !_isSelectionMode && isSortedByTitle;

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 720;
            final crossAxisCount = isWide ? 2 : 1;
            final showActiveScrubber =
                showScrubber && constraints.maxHeight >= 360;

            Widget buildSongItem(BuildContext context, int index) {
              final song = songs[index];
              return GestureDetector(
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
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.smMd,
                        AppSpacing.xsSm,
                      ),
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
                            final bloc = context.read<LibraryBloc>();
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
                                child: SizedBox(height: _listGap),
                              ),
                              if (!_isSelectionMode)
                                SliverToBoxAdapter(
                                  child: Padding(
                                    key: _headerKey,
                                    padding: EdgeInsetsDirectional.fromSTEB(
                                      AppSpacing.md,
                                      AppSpacing.xs,
                                      showActiveScrubber
                                          ? AppSpacing.lgXl
                                          : AppSpacing.smMd,
                                      AppSpacing.xs,
                                    ),
                                    child: SongsBrowseHeader(
                                      songs: songs,
                                      sortType: state.sortType,
                                      sortOrder: state.sortOrder,
                                      totalDuration: _cachedTotalDuration,
                                    ),
                                  ),
                                ),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: _listGap),
                              ),
                              if (isWide)
                                SliverPadding(
                                  padding: EdgeInsetsDirectional.only(
                                    start: AppSpacing.sm,
                                    end: showActiveScrubber
                                        ? AppSpacing.lgXl
                                        : AppSpacing.sm,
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
                                  padding: EdgeInsetsDirectional.only(
                                    end: showActiveScrubber
                                        ? AppSizing.size28
                                        : 0,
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
                                  height: _isSelectionMode
                                      ? AppSpacing.sm
                                      : AppSpacing.lg,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (showActiveScrubber)
                          PositionedDirectional(
                            end: 2,
                            top: 8,
                            bottom: 16,
                            child: AlphabetScrubber(
                              letters: _cachedScrubberLetters,
                              activeLetter: _activeLetter,
                              onLetterChanged: (letter) {
                                if (letter != null && letter != _activeLetter) {
                                  HapticFeedback.selectionClick();
                                  _jumpToLetter(
                                    letter,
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
                              duration: reduceMotion
                                  ? Duration.zero
                                  : AppMotion.fast,
                              curve: Curves.easeOutBack,
                              child: AnimatedOpacity(
                                opacity: _activeLetter != null ? 1.0 : 0.0,
                                duration: reduceMotion
                                    ? Duration.zero
                                    : AppMotion.fast,
                                child: Container(
                                  width: AppSizing.size68,
                                  height: AppSizing.size68,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: colorScheme.primary,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.lg,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AppArtworkColors.background
                                            .withValues(alpha: 0.35),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    _activeLetter ?? '',
                                    style: TextStyle(
                                      fontSize: AppSizing.font30,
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
                    ),
                  ),
                  if (_isSelectionMode)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.smMd,
                        0,
                        AppSpacing.smMd,
                        AppSpacing.smMd,
                      ),
                      child: SongSelectionActionBar(
                        hasSelection: activeSelectedCount > 0,
                        isBusy: _isBulkBusy,
                        onPlayNext: () => _playSelectedNext(songs),
                        onAddToQueue: () => _addSelectedToQueue(songs),
                        onAddToPlaylist: () =>
                            unawaited(_addSelectedToPlaylist(songs)),
                        onShare: () => unawaited(_shareSelectedSongs(songs)),
                        onDelete: () => unawaited(_deleteSelectedSongs(songs)),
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
}
