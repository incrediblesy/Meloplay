import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/layout/empty_state_view.dart';
import 'package:meloplay/src/core/shared/layout/marquee_text.dart';
import 'package:meloplay/src/core/shared/layout/media_collection_header.dart';
import 'package:meloplay/src/core/shared/songs/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/core/shared/songs/song_selection_bar.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';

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

  @override
  State<SmartCollectionScaffold> createState() =>
      _SmartCollectionScaffoldState();
}

class _SmartCollectionScaffoldState extends State<SmartCollectionScaffold> {
  final ScrollController _scrollController = ScrollController();
  bool _isCollapsed = false;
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

  Future<void> _runBulkAction(Future<bool> Function(List<SongModel>) action) async {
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
    super.dispose();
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
    final runtime = formatTotalRuntime(widget.songs);
    final defaultSubtitle = [
      '${widget.songs.length} ${l10n.tr(widget.songs.length == 1 ? 'songSingular' : 'songPlural')}',
      if (runtime.isNotEmpty) runtime,
    ].join(' • ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
      child: Column(
        children: [
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: 0.88),
                  accent.withValues(alpha: 0.48),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.32),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Icon(widget.icon, size: 46, color: Colors.white),
          ),
          const SizedBox(height: 14),
          MarqueeText(
            widget.title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: colorScheme.onSurface,
            ),
          ),
          if (!widget.isLoading || widget.subtitleOverride != null) ...[
            const SizedBox(height: 3),
            Text(
              widget.subtitleOverride ?? defaultSubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurface.withValues(alpha: 0.64),
              ),
            ),
          ],
          if (widget.headerExtra != null) ...[
            const SizedBox(height: 14),
            widget.headerExtra!,
          ],
          if (widget.songs.isNotEmpty) ...[
            const SizedBox(height: 14),
            PlayShuffleBar(songs: widget.songs, playLabel: l10n.tr('play')),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
              : widget.actions,
          title: _isSelectionMode
              ? Text(
                  '$activeSelectedCount ${l10n.tr('selected')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                )
              : AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: _isCollapsed || !showHeader ? 1.0 : 0.0,
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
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
        if (widget.isLoading)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (widget.errorMessage != null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: Text(widget.errorMessage!)),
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
        else ...[
          SliverFixedExtentList(
            itemExtent: AppSizing.songListExtent,
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final song = widget.songs[index];
                final child = _isSelectionMode
                    ? SongListTile(
                        song: song,
                        songs: widget.songs,
                        isSelectionMode: true,
                        isSelected: _selectedIds.contains(song.id),
                        onSelectionChanged: (_) =>
                            _toggleSongSelection(song.id),
                      )
                    : (widget.itemBuilder != null
                          ? widget.itemBuilder!(context, song, index)
                          : SongListTile(song: song, songs: widget.songs));
                return RepaintBoundary(
                  child: widget.enableSelection && !_isSelectionMode
                      ? GestureDetector(
                          onLongPress: () => _enterSelectionMode(song.id),
                          child: child,
                        )
                      : child,
                );
              },
              childCount: widget.songs.length,
              addAutomaticKeepAlives: false,
            ),
          ),
          const SliverToBoxAdapter(
            child: SizedBox(height: AppSizing.bottomBarClearance),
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
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: SongSelectionActionBar(
                    hasSelection: activeSelectedCount > 0,
                    isBusy: _isBulkBusy,
                    onPlayNext: () {
                      SongBulkActions.playNext(context, _selectedSongs);
                      _exitSelectionMode();
                    },
                    onAddToQueue: () {
                      SongBulkActions.addToQueue(context, _selectedSongs);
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
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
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
