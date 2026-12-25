import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/app/widgets/layout/song_row_metrics.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';
import 'package:meloplay/src/shared/media/presentation/collections/media_collection_header.dart';
import 'package:meloplay/src/app/widgets/songs/play_shuffle_bar.dart';
import 'package:meloplay/src/app/widgets/player/player_bottom_app_bar.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/shared/presentation/songs/song_selection_bar.dart';
import 'package:meloplay/src/app/widgets/songs/song_bulk_actions.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

/// Shared ambient collapsing-header scaffold reused across all collection
/// detail screens (`AlbumPage`, `ArtistPage`, `GenrePage`, `FolderPage`,
/// `PlaylistDetailsPage`, `FavoritesPage`, `RecentsPage`, `RecentlyAddedPage`,
/// and `MostPlayedPage`).
class SmartCollectionScaffold extends StatefulWidget {
  const SmartCollectionScaffold({
    super.key,
    required this.title,
    required this.songs,
    required this.isLoading,
    required this.emptyTitle,
    this.icon = Icons.music_note_rounded,
    this.accentColor,
    this.emptySubtitle,
    this.emptyIcon,
    this.emptyAction,
    this.subtitleOverride,
    this.headerExtra,
    this.customHeader,
    this.showHeaderWhenEmpty = false,
    this.itemBuilder,
    this.actions,
    this.onRefresh,
    this.errorMessage,
    this.collapseOffset = 140,
    this.enableSelection = true,
    this.onBulkRemoveFromPlaylist,
    this.rowLeadingBuilder,
  });

  final String title;
  final IconData icon;
  final Color? accentColor;
  final List<SongModel> songs;
  final bool isLoading;
  final String emptyTitle;
  final String? emptySubtitle;
  final IconData? emptyIcon;
  final Widget? emptyAction;
  final String? subtitleOverride;
  final Widget? headerExtra;
  final Widget? customHeader;
  final bool showHeaderWhenEmpty;
  final Widget Function(BuildContext context, SongModel song, int index)?
  itemBuilder;
  final List<Widget>? actions;
  final Future<void> Function()? onRefresh;
  final String? errorMessage;
  final double collapseOffset;
  final bool enableSelection;
  final Future<bool> Function(List<SongModel> songs)? onBulkRemoveFromPlaylist;

  /// Optional widget rendered directly above the song row at [index], used for
  /// section separators such as disc headings. When provided the list switches
  /// from a fixed-extent sliver to a variable-extent sliver.
  final Widget Function(BuildContext context, int index)? rowLeadingBuilder;

  @override
  State<SmartCollectionScaffold> createState() =>
      _SmartCollectionScaffoldState();
}

class _SmartCollectionScaffoldState extends State<SmartCollectionScaffold> {
  static const int _filterThreshold = 15;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _filterController = TextEditingController();
  bool _isCollapsed = false;
  bool _showFilter = false;
  String _filterQuery = '';
  final Set<int> _selectedIds = {};
  bool _isSelectionMode = false;
  bool _isBulkBusy = false;

  void _enterSelectionMode(int songId) {
    if (!widget.enableSelection) return;
    HapticFeedback.selectionClick();
    setState(() {
      _isSelectionMode = true;
      _selectedIds
        ..clear()
        ..add(songId);
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _isSelectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSongSelection(int songId) {
    setState(() {
      if (!_selectedIds.add(songId)) {
        _selectedIds.remove(songId);
      }
    });
  }

  List<SongModel> get _selectedSongs =>
      widget.songs.where((s) => _selectedIds.contains(s.id)).toList();

  Future<void> _runBulkAction(
    Future<bool> Function(List<SongModel>) action,
  ) async {
    if (_isBulkBusy) return;
    final selected = _selectedSongs;
    if (selected.isEmpty) return;
    setState(() => _isBulkBusy = true);
    try {
      final done = await action(selected);
      if (mounted && done) {
        _exitSelectionMode();
      }
    } finally {
      if (mounted) setState(() => _isBulkBusy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  List<SongModel> get _visibleSongs {
    final q = _filterQuery.trim().toLowerCase();
    if (!_showFilter || q.isEmpty) return widget.songs;
    return widget.songs.where((song) {
      return song.title.toLowerCase().contains(q) ||
          (song.artist ?? '').toLowerCase().contains(q) ||
          (song.album ?? '').toLowerCase().contains(q);
    }).toList();
  }

  void _toggleFilter() {
    setState(() {
      _showFilter = !_showFilter;
      if (!_showFilter) {
        _filterController.clear();
        _filterQuery = '';
      }
    });
  }

  void _handleScroll() {
    final collapsed =
        _scrollController.hasClients &&
        _scrollController.offset > widget.collapseOffset;
    if (collapsed != _isCollapsed) {
      setState(() => _isCollapsed = collapsed);
    }
  }

  Widget _buildDefaultHeader(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final accent = widget.accentColor ?? colorScheme.primary;
    final runtime = formatTotalRuntime(widget.songs, l10n);
    final defaultSubtitle = [
      '${widget.songs.length} ${l10n.tr(widget.songs.length == 1 ? 'songSingular' : 'songPlural')}',
      if (runtime.isNotEmpty) runtime,
    ].join(' • ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lgSm,
        AppSpacing.viewTop,
        AppSpacing.lgSm,
        AppSpacing.mdSm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: AppSizing.size48,
                height: AppSizing.size48,
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    accent.withValues(alpha: 0.12),
                    colorScheme.surfaceContainerLow,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  widget.icon,
                  size: AppSizing.size24,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: AppSpacing.smMd),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MarqueeText(
                      widget.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (!widget.isLoading || widget.subtitleOverride != null)
                      Text(
                        widget.subtitleOverride ?? defaultSubtitle,
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (widget.headerExtra != null) ...[
            const SizedBox(height: AppSpacing.mdSm),
            widget.headerExtra!,
          ],
          if (widget.songs.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.mdSm),
            PlayShuffleBar(songs: widget.songs, playLabel: l10n.tr('play')),
          ],
        ],
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    List<SongModel> visibleSongs,
    int index,
  ) {
    final song = visibleSongs[index];
    final child = _isSelectionMode
        ? SongListTile(
            song: song,
            songs: widget.songs,
            isSelectionMode: true,
            isSelected: _selectedIds.contains(song.id),
            onSelectionChanged: (_) => _toggleSongSelection(song.id),
          )
        : (_showFilter && _filterQuery.trim().isNotEmpty) ||
              widget.itemBuilder == null
        ? SongListTile(song: song, songs: visibleSongs)
        : widget.itemBuilder!(context, song, index);
    return RepaintBoundary(
      child: widget.enableSelection && !_isSelectionMode
          ? GestureDetector(
              onLongPress: () => _enterSelectionMode(song.id),
              child: child,
            )
          : child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasCurrentTrack = context.select<PlayerBloc, bool>(
      (bloc) => bloc.state.currentSong != null,
    );
    final colorScheme = Theme.of(context).colorScheme;
    final accent = widget.accentColor;

    final collapsedBg = accent != null
        ? Color.alphaBlend(
            accent.withValues(
              alpha: Theme.of(context).brightness == Brightness.dark
                  ? 0.24
                  : 0.14,
            ),
            colorScheme.surface,
          )
        : colorScheme.surface;

    final showHeader =
        widget.showHeaderWhenEmpty ||
        (!widget.isLoading &&
            widget.errorMessage == null &&
            widget.songs.isNotEmpty);

    final l10n = AppLocalizations.of(context);
    final canFilter = widget.songs.length > _filterThreshold;
    final visibleSongs = _visibleSongs;
    final activeSelectedCount = _isSelectionMode
        ? widget.songs.where((s) => _selectedIds.contains(s.id)).length
        : 0;
    final allSelected =
        widget.songs.isNotEmpty && activeSelectedCount == widget.songs.length;

    final scrollView = CustomScrollView(
      controller: _scrollController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverAppBar(
          pinned: true,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: _isSelectionMode || _isCollapsed
              ? collapsedBg.withValues(alpha: 0.96)
              : Colors.transparent,
          surfaceTintColor: Colors.transparent,
          leading: _isSelectionMode
              ? IconButton(
                  onPressed: _exitSelectionMode,
                  icon: const Icon(Icons.close_rounded),
                  tooltip: l10n.tr('cancel'),
                )
              : null,
          actions: _isSelectionMode
              ? [
                  TextButton(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        if (allSelected) {
                          _selectedIds.clear();
                        } else {
                          _selectedIds
                            ..clear()
                            ..addAll(widget.songs.map((s) => s.id));
                        }
                      });
                    },
                    child: Text(
                      allSelected ? l10n.tr('none') : l10n.tr('all'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ]
              : [
                  if (canFilter)
                    IconButton(
                      icon: Icon(
                        _showFilter
                            ? Icons.search_off_rounded
                            : Icons.search_rounded,
                      ),
                      tooltip: l10n.tr('filterSongs'),
                      onPressed: _toggleFilter,
                    ),
                  ...?widget.actions,
                ],
          title: _isSelectionMode
              ? Text(
                  '$activeSelectedCount ${l10n.tr('selected')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: AppSizing.font18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                )
              : AnimatedOpacity(
                  duration: AppMotion.resolve(
                    context,
                    const Duration(milliseconds: 180),
                  ),
                  opacity: _isCollapsed || !showHeader ? 1.0 : 0.0,
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppSizing.font18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
        ),
        if (showHeader)
          SliverToBoxAdapter(
            child: widget.customHeader ?? _buildDefaultHeader(context),
          ),
        if (_showFilter && canFilter && !_isSelectionMode)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.smLg,
              ),
              child: TextField(
                controller: _filterController,
                onChanged: (v) => setState(() => _filterQuery = v),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l10n.tr('filterSongs'),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: AppSizing.size19,
                  ),
                  suffixIcon: _filterQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.close_rounded,
                            size: AppSizing.size18,
                          ),
                          tooltip: l10n.tr('clear'),
                          onPressed: () {
                            _filterController.clear();
                            setState(() => _filterQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.45,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.smLg,
                  ),
                ),
              ),
            ),
          ),
        if (widget.isLoading)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: AppLoadingView(),
          )
        else if (widget.errorMessage != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyStateView(
              icon: Icons.error_outline_rounded,
              title: l10n.tr('error'),
              subtitle: widget.errorMessage!,
              action: widget.onRefresh != null
                  ? FilledButton.tonalIcon(
                      onPressed: () => unawaited(widget.onRefresh!()),
                      icon: const Icon(
                        Icons.refresh_rounded,
                        size: AppSizing.size18,
                      ),
                      label: Text(l10n.tr('retry')),
                    )
                  : null,
            ),
          )
        else if (widget.songs.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyStateView(
              icon: widget.emptyIcon ?? widget.icon,
              title: widget.emptyTitle,
              subtitle: widget.emptySubtitle,
              action: widget.emptyAction,
            ),
          )
        else if (visibleSongs.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyStateView(
              icon: Icons.music_off_rounded,
              title: l10n.tr('noMatchingSongs'),
            ),
          )
        else ...[
          if (widget.rowLeadingBuilder == null)
            SliverFixedExtentList(
              itemExtent: SongRowMetrics.extent(context),
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildRow(context, visibleSongs, index),
                childCount: visibleSongs.length,
                addAutomaticKeepAlives: false,
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final leadingBuilder =
                      _showFilter && _filterQuery.trim().isNotEmpty
                      ? null
                      : widget.rowLeadingBuilder;
                  final leading = leadingBuilder?.call(context, index);
                  if (leading == null) {
                    return _buildRow(context, visibleSongs, index);
                  }
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      leading,
                      _buildRow(context, visibleSongs, index),
                    ],
                  );
                },
                childCount: visibleSongs.length,
                addAutomaticKeepAlives: false,
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: _isSelectionMode
                  ? AppSizing.bottomBarClearance
                  : hasCurrentTrack
                  ? PlayerBottomAppBar.reservedExtent(context)
                  : 0,
            ),
          ),
        ],
      ],
    );

    return PopScope(
      canPop: !_isSelectionMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isSelectionMode) {
          _exitSelectionMode();
        }
      },
      child: Scaffold(
        extendBody: true,
        bottomNavigationBar: _isSelectionMode
            ? SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.smMd,
                    0,
                    AppSpacing.smMd,
                    AppSpacing.smMd,
                  ),
                  child: SongSelectionActionBar(
                    hasSelection: activeSelectedCount > 0,
                    isBusy: _isBulkBusy,
                    onPlayNext: () {
                      unawaited(
                        SongBulkActions.playNext(context, _selectedSongs),
                      );
                      _exitSelectionMode();
                    },
                    onAddToQueue: () {
                      unawaited(
                        SongBulkActions.addToQueue(context, _selectedSongs),
                      );
                      _exitSelectionMode();
                    },
                    onAddToPlaylist: () => unawaited(
                      _runBulkAction(
                        (s) => SongBulkActions.addToPlaylist(context, s),
                      ),
                    ),
                    onShare: () => unawaited(
                      _runBulkAction(
                        (s) => SongBulkActions.shareSongs(context, s),
                      ),
                    ),
                    onRemoveFromPlaylist:
                        widget.onBulkRemoveFromPlaylist != null
                        ? () => unawaited(
                            _runBulkAction(widget.onBulkRemoveFromPlaylist!),
                          )
                        : null,
                    onDelete: () => unawaited(
                      _runBulkAction((s) async {
                        final deleted = await SongBulkActions.deleteSongs(
                          context,
                          s,
                        );
                        if (deleted > 0) {
                          await widget.onRefresh?.call();
                          return true;
                        }
                        return false;
                      }),
                    ),
                  ),
                ),
              )
            : const PlayerBottomAppBar(),
        body: AnimatedContainer(
          duration: AppMotion.resolve(
            context,
            const Duration(milliseconds: 200),
          ),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            gradient: buildCollectionAmbientGradient(context, accent),
          ),
          child: widget.onRefresh != null
              ? RefreshIndicator(
                  onRefresh: widget.onRefresh!,
                  child: scrollView,
                )
              : scrollView,
        ),
      ),
    );
  }
}
