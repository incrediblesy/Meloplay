import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/shared/presentation/songs/collection_actions.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/shared/media/presentation/songs/quick_play_button.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/library/presentation/collection_grid_metrics.dart';

enum _AlbumSort { titleAZ, titleZA, artistAZ, mostTracks }

class AlbumsView extends StatefulWidget {
  const AlbumsView({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  State<AlbumsView> createState() => _AlbumsViewState();
}

class _AlbumsViewState extends State<AlbumsView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  _AlbumSort _sort = _AlbumSort.titleAZ;
  bool _isGridView = true;

  String _sortLabel(AppLocalizations l10n) => switch (_sort) {
    _AlbumSort.titleAZ => l10n.tr('sortNameAZ'),
    _AlbumSort.titleZA => l10n.tr('sortNameZA'),
    _AlbumSort.artistAZ => l10n.tr('sortArtistAZ'),
    _AlbumSort.mostTracks => l10n.tr('sortMostTracks'),
  };

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<AppStorage>()) {
      final storage = sl<AppStorage>();
      final sortIdx = storage.getValue<int>(
        HiveBox.albumsSortKey,
        defaultValue: 0,
      );
      if (sortIdx >= 0 && sortIdx < _AlbumSort.values.length) {
        _sort = _AlbumSort.values[sortIdx];
      }
      _isGridView = storage.getValue<bool>(
        HiveBox.albumsGridViewKey,
        defaultValue: true,
      );
    }
    final bloc = context.read<LibraryBloc>();
    if (bloc.state.albums.isEmpty) {
      bloc.add(GetAlbumsEvent());
    }
  }

  List<AlbumModel> _sortedAlbums(List<AlbumModel> albums) {
    final list = List<AlbumModel>.from(albums);
    switch (_sort) {
      case _AlbumSort.titleAZ:
        list.sort(
          (a, b) => a.album.toLowerCase().compareTo(b.album.toLowerCase()),
        );
      case _AlbumSort.titleZA:
        list.sort(
          (a, b) => b.album.toLowerCase().compareTo(a.album.toLowerCase()),
        );
      case _AlbumSort.artistAZ:
        list.sort(
          (a, b) => (a.artist ?? '').toLowerCase().compareTo(
            (b.artist ?? '').toLowerCase(),
          ),
        );
      case _AlbumSort.mostTracks:
        list.sort((a, b) => b.numOfSongs.compareTo(a.numOfSongs));
    }
    return list;
  }

  void _openSortSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showCollectionSortSheet<_AlbumSort>(
      context: context,
      title: l10n.tr('sortBy'),
      current: _sort,
      options: [
        CollectionSortOption(
          value: _AlbumSort.titleAZ,
          label: l10n.tr('sortNameAZ'),
          icon: Icons.sort_by_alpha_rounded,
        ),
        CollectionSortOption(
          value: _AlbumSort.titleZA,
          label: l10n.tr('sortNameZA'),
          icon: Icons.sort_by_alpha_rounded,
        ),
        CollectionSortOption(
          value: _AlbumSort.artistAZ,
          label: l10n.tr('sortArtistAZ'),
          icon: Icons.person_outline_rounded,
        ),
        CollectionSortOption(
          value: _AlbumSort.mostTracks,
          label: l10n.tr('sortMostTracks'),
          icon: Icons.format_list_numbered_rounded,
        ),
      ],
      onSelected: (value) {
        setState(() => _sort = value);
        if (sl.isRegistered<AppStorage>()) {
          unawaited(
            sl<AppStorage>().setValue(HiveBox.albumsSortKey, value.index),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<LibraryBloc, LibraryState>(
      buildWhen: (prev, curr) =>
          prev.albums != curr.albums || prev.isLoading != curr.isLoading,
      builder: (context, state) {
        if (state.isLoading && state.albums.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final l10n = AppLocalizations.of(context);
        if (state.albums.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              context.read<LibraryBloc>().add(
                GetAlbumsEvent(forceRefresh: true),
              );
            },
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: EmptyStateView(
                    icon: Icons.album_rounded,
                    title: l10n.tr('noAlbums'),
                    subtitle: l10n.tr('pullToRefresh'),
                  ),
                ),
              ),
            ),
          );
        }

        final albums = _sortedAlbums(state.albums);
        final summary =
            '${albums.length} ${albums.length == 1 ? l10n.tr('albumSingular') : l10n.tr('albums').toLowerCase()}';

        return RefreshIndicator(
          onRefresh: () async {
            context.read<LibraryBloc>().add(GetAlbumsEvent(forceRefresh: true));
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = CollectionGridMetrics.crossAxisCount(
                constraints.maxWidth,
              );
              final textScaler = MediaQuery.textScalerOf(context);
              final horizontalPadding = _isGridView ? 32.0 : 24.0;
              final cellWidth =
                  (constraints.maxWidth -
                      horizontalPadding -
                      14 * (crossAxisCount - 1)) /
                  crossAxisCount;
              final gridItemExtent = CollectionGridMetrics.artworkItemExtent(
                artworkWidth: cellWidth,
                textScaler: textScaler,
                metadataSpacing: 20,
              );
              final titleLineHeight = textScaler.scale(14);
              final subtitleLineHeight = textScaler.scale(12);
              final listExtent =
                  (16 + 54 + titleLineHeight + subtitleLineHeight + 2.5)
                      .clamp(72.0, 140.0)
                      .toDouble();

              return CustomScrollView(
                controller: widget.scrollController,
                scrollCacheExtent: const ScrollCacheExtent.pixels(500),
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: LibrarySectionBar(
                      summary: summary,
                      sortLabel: _sortLabel(l10n),
                      onSort: () => _openSortSheet(context),
                      isGridView: _isGridView,
                      onToggleView: () {
                        final next = !_isGridView;
                        setState(() => _isGridView = next);
                        if (sl.isRegistered<AppStorage>()) {
                          unawaited(
                            sl<AppStorage>().setValue(
                              HiveBox.albumsGridViewKey,
                              next,
                            ),
                          );
                        }
                      },
                    ),
                  ),
                  if (_isGridView)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      sliver: SliverGrid(
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 18,
                          mainAxisExtent: gridItemExtent,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => RepaintBoundary(
                            child: _AlbumCard(album: albums[index]),
                          ),
                          childCount: albums.length,
                          addAutomaticKeepAlives: false,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                      sliver: SliverFixedExtentList(
                        itemExtent: listExtent,
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => RepaintBoundary(
                            child: _AlbumListTile(album: albums[index]),
                          ),
                          childCount: albums.length,
                          addAutomaticKeepAlives: false,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album});

  final AlbumModel album;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final subtitle =
        '${album.artist ?? l10n.tr('unknown')} • ${album.numOfSongs} ${l10n.tr(album.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByAlbum(album.id);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.albumRoute, arguments: album),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: album.album,
        subtitle: subtitle,
        fetchSongs: fetchSongs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colorScheme.onSurface.withValues(
                    alpha: isDark ? 0.12 : 0.08,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.10),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag:
                          'album_art_${album.getMap['group_key'] ?? '${album.id}_${album.album}_${album.artist ?? ''}'}',
                      child: CachedArtwork(
                        id: album.id,
                        type: ArtworkKind.album,
                        size: null,
                        decodeSize: 512,
                        borderRadius: 0,
                        placeholderIcon: Icons.album_rounded,
                      ),
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: QuickPlayButton(
                        onTap: () => playCollection(context, fetchSongs),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              album.album,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
                letterSpacing: -0.15,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurface.withValues(alpha: 0.58),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AlbumListTile extends StatelessWidget {
  const _AlbumListTile({required this.album});

  final AlbumModel album;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final subtitle =
        '${album.artist ?? l10n.tr('unknown')} • ${album.numOfSongs} ${l10n.tr(album.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByAlbum(album.id);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.albumRoute, arguments: album),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: album.album,
        subtitle: subtitle,
        fetchSongs: fetchSongs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colorScheme.onSurface.withValues(
                    alpha: isDark ? 0.12 : 0.08,
                  ),
                ),
              ),
              child: Hero(
                tag:
                    'album_art_${album.getMap['group_key'] ?? '${album.id}_${album.album}_${album.artist ?? ''}'}',
                child: CachedArtwork(
                  id: album.id,
                  type: ArtworkKind.album,
                  size: 54,
                  decodeSize: 160,
                  borderRadius: 11,
                  placeholderIcon: Icons.album_rounded,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.15,
                    ),
                  ),
                  const SizedBox(height: 2.5),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colorScheme.onSurface.withValues(alpha: 0.58),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            QuickPlayButton(
              iconSize: 18,
              padding: const EdgeInsets.all(6),
              onTap: () => playCollection(context, fetchSongs),
            ),
          ],
        ),
      ),
    );
  }
}
