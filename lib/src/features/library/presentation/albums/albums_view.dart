import 'dart:async';

import 'package:meloplay/src/features/library/presentation/albums/album_browse_items.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/shared/media/presentation/collections/collection_browse_layout.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/library/presentation/collection_grid_metrics.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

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
    if (AppScope.maybe<AppPreferences>(context) != null) {
      final storage = AppScope.require<AppPreferences>(context);
      final sortIdx = storage.getOrDefault<int>(PreferenceKey.albumsSort, 0);
      if (sortIdx >= 0 && sortIdx < _AlbumSort.values.length) {
        _sort = _AlbumSort.values[sortIdx];
      }
      _isGridView = storage.getOrDefault<bool>(PreferenceKey.albumsGrid, true);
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
        if (AppScope.maybe<AppPreferences>(context) != null) {
          unawaited(
            AppScope.require<AppPreferences>(context)
                .set(PreferenceKey.albumsSort, value.index),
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
          return const AppLoadingView();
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
              final textScaler = MediaQuery.textScalerOf(context);
              final crossAxisCount = CollectionGridMetrics.crossAxisCount(
                constraints.maxWidth,
                textScale: textScaler.scale(14) / 14,
              );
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

              return CollectionBrowseLayout(
                controller: widget.scrollController,
                summary: summary,
                sortLabel: _sortLabel(l10n),
                isGridView: _isGridView,
                onSort: () => _openSortSheet(context),
                onToggleView: () {
                  final next = !_isGridView;
                  setState(() => _isGridView = next);
                  if (AppScope.maybe<AppPreferences>(context) != null) {
                    unawaited(
                      AppScope.require<AppPreferences>(context)
                          .set(PreferenceKey.albumsGrid, next),
                    );
                  }
                },
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 14,
                mainAxisSpacing: 18,
                gridItemExtent: gridItemExtent,
                listItemExtent: listExtent,
                itemCount: albums.length,
                gridItemBuilder: (context, index) => RepaintBoundary(
                  child: AlbumBrowseCard(album: albums[index]),
                ),
                listItemBuilder: (context, index) => RepaintBoundary(
                  child: AlbumBrowseListTile(album: albums[index]),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
