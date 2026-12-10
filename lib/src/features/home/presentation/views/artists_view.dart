import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/core/shared/songs/collection_actions.dart';
import 'package:meloplay/src/core/shared/layout/empty_state_view.dart';
import 'package:meloplay/src/core/shared/layout/library_section_bar.dart';
import 'package:meloplay/src/core/shared/songs/quick_play_button.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

enum _ArtistSort { nameAZ, mostTracks, nameZA }

class ArtistsView extends StatefulWidget {
  const ArtistsView({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  State<ArtistsView> createState() => _ArtistsViewState();
}

class _ArtistsViewState extends State<ArtistsView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  _ArtistSort _sort = _ArtistSort.nameAZ;
  bool _isGridView = true;

  String _sortLabel(AppLocalizations l10n) => switch (_sort) {
    _ArtistSort.nameAZ => l10n.tr('sortNameAZ'),
    _ArtistSort.nameZA => l10n.tr('sortNameZA'),
    _ArtistSort.mostTracks => l10n.tr('sortMostTracks'),
  };

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<AppStorage>()) {
      final storage = sl<AppStorage>();
      final sortIdx = storage.getValue<int>(
        HiveBox.artistsSortKey,
        defaultValue: 0,
      );
      if (sortIdx >= 0 && sortIdx < _ArtistSort.values.length) {
        _sort = _ArtistSort.values[sortIdx];
      }
      _isGridView = storage.getValue<bool>(
        HiveBox.artistsGridViewKey,
        defaultValue: true,
      );
    }
    final bloc = context.read<HomeBloc>();
    if (bloc.state.artists.isEmpty) {
      bloc.add(GetArtistsEvent());
    }
  }

  List<ArtistModel> _sortedArtists(List<ArtistModel> artists) {
    final list = List<ArtistModel>.from(artists);
    switch (_sort) {
      case _ArtistSort.nameAZ:
        list.sort(
          (a, b) => a.artist.toLowerCase().compareTo(b.artist.toLowerCase()),
        );
      case _ArtistSort.nameZA:
        list.sort(
          (a, b) => b.artist.toLowerCase().compareTo(a.artist.toLowerCase()),
        );
      case _ArtistSort.mostTracks:
        list.sort(
          (a, b) => (b.numberOfTracks ?? 0).compareTo(a.numberOfTracks ?? 0),
        );
    }
    return list;
  }

  void _openSortSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showCollectionSortSheet<_ArtistSort>(
      context: context,
      title: l10n.tr('sortBy'),
      current: _sort,
      options: [
        CollectionSortOption(
          value: _ArtistSort.nameAZ,
          label: l10n.tr('sortNameAZ'),
          icon: Icons.sort_by_alpha_rounded,
        ),
        CollectionSortOption(
          value: _ArtistSort.nameZA,
          label: l10n.tr('sortNameZA'),
          icon: Icons.sort_by_alpha_rounded,
        ),
        CollectionSortOption(
          value: _ArtistSort.mostTracks,
          label: l10n.tr('sortMostTracks'),
          icon: Icons.format_list_numbered_rounded,
        ),
      ],
      onSelected: (value) {
        setState(() => _sort = value);
        if (sl.isRegistered<AppStorage>()) {
          unawaited(
            sl<AppStorage>().setValue(HiveBox.artistsSortKey, value.index),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<HomeBloc, HomeState>(
      buildWhen: (prev, curr) =>
          prev.artists != curr.artists || prev.isLoading != curr.isLoading,
      builder: (context, state) {
        if (state.isLoading && state.artists.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final l10n = AppLocalizations.of(context);
        if (state.artists.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              context.read<HomeBloc>().add(GetArtistsEvent(forceRefresh: true));
            },
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: EmptyStateView(
                    icon: Icons.person_outline_rounded,
                    title: l10n.tr('noArtists'),
                    subtitle: l10n.tr('pullToRefresh'),
                  ),
                ),
              ),
            ),
          );
        }

        final artists = _sortedArtists(state.artists);
        final summary =
            '${artists.length} ${artists.length == 1 ? l10n.tr('artistSingular') : l10n.tr('artists').toLowerCase()}';

        return RefreshIndicator(
          onRefresh: () async {
            context.read<HomeBloc>().add(GetArtistsEvent(forceRefresh: true));
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth >= 900
                  ? 4
                  : constraints.maxWidth >= 600
                  ? 3
                  : 2;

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
                              HiveBox.artistsGridViewKey,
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
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 20,
                          childAspectRatio: 0.80,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => RepaintBoundary(
                            child: _ArtistCard(artist: artists[index]),
                          ),
                          childCount: artists.length,
                          addAutomaticKeepAlives: false,
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                      sliver: SliverFixedExtentList(
                        itemExtent: 70,
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => RepaintBoundary(
                            child: _ArtistListTile(artist: artists[index]),
                          ),
                          childCount: artists.length,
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

String _artistSubtitle(ArtistModel artist, AppLocalizations l10n) {
  final tracks = artist.numberOfTracks ?? 0;
  final albums = artist.numberOfAlbums ?? 0;
  final trackText =
      '$tracks ${l10n.tr(tracks == 1 ? 'songSingular' : 'songPlural')}';
  if (albums > 0) {
    final albumLabel = albums == 1
        ? l10n.tr('albumSingular')
        : l10n.tr('albums').toLowerCase();
    return '$albums $albumLabel • $trackText';
  }
  return trackText;
}

class _ArtistCard extends StatelessWidget {
  const _ArtistCard({required this.artist});

  final ArtistModel artist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final countLabel = _artistSubtitle(artist, l10n);

    Future<List<SongModel>> fetchSongs() =>
        context.read<HomeBloc>().repository.getSongsByArtist(artist.id);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.artistRoute, arguments: artist),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: artist.artist,
        subtitle: countLabel,
        fetchSongs: fetchSongs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colorScheme.onSurface.withValues(
                        alpha: isDark ? 0.14 : 0.08,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.36 : 0.10,
                        ),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'artist_art_${artist.id}_${artist.artist}',
                        child: ClipOval(
                          child: CachedArtwork(
                            id: artist.id,
                            type: ArtworkKind.artist,
                            size: null,
                            decodeSize: 512,
                            borderRadius: 0,
                            placeholderIcon: Icons.person_rounded,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: QuickPlayButton(
                          iconSize: 18,
                          onTap: () => playCollection(context, fetchSongs),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              artist.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
                letterSpacing: -0.15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              countLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurface.withValues(alpha: 0.58),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArtistListTile extends StatelessWidget {
  const _ArtistListTile({required this.artist});

  final ArtistModel artist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final subtitle = _artistSubtitle(artist, l10n);

    Future<List<SongModel>> fetchSongs() =>
        context.read<HomeBloc>().repository.getSongsByArtist(artist.id);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.artistRoute, arguments: artist),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: artist.artist,
        subtitle: subtitle,
        fetchSongs: fetchSongs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: colorScheme.onSurface.withValues(
                    alpha: isDark ? 0.14 : 0.08,
                  ),
                ),
              ),
              child: Hero(
                tag: 'artist_art_${artist.id}_${artist.artist}',
                child: ClipOval(
                  child: CachedArtwork(
                    id: artist.id,
                    type: ArtworkKind.artist,
                    size: 52,
                    decodeSize: 160,
                    borderRadius: 0,
                    placeholderIcon: Icons.person_rounded,
                  ),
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
                    artist.artist,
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
