import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/search/bloc/search_bloc.dart';
import 'package:meloplay/src/features/search/presentation/widgets/search_history_panel.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/shared/media/presentation/songs/song_list_tile.dart';
import 'package:meloplay/src/shared/presentation/layout/song_row_metrics.dart';

enum SearchFilter { all, songs, albums, artists, genres }

class SearchResultsContent extends StatelessWidget {
  const SearchResultsContent({
    required this.state,
    required this.query,
    required this.history,
    required this.filter,
    required this.scrollController,
    required this.onResetScroll,
    required this.onFilterChanged,
    required this.onRetryQuery,
    required this.onSaveSearchTerm,
    required this.onClearHistory,
    required this.onRemoveHistory,
    required this.onSelectHistory,
    super.key,
  });

  final SearchState state;
  final String query;
  final List<String> history;
  final SearchFilter filter;
  final ScrollController scrollController;
  final VoidCallback onResetScroll;
  final ValueChanged<SearchFilter> onFilterChanged;
  final ValueChanged<String> onRetryQuery;
  final ValueChanged<String> onSaveSearchTerm;
  final VoidCallback onClearHistory;
  final ValueChanged<String> onRemoveHistory;
  final ValueChanged<String> onSelectHistory;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final currentState = state;
    if (query.trim().isEmpty || currentState is SearchInitial) {
      if (history.isNotEmpty) {
        return SearchHistoryPanel(
          history: history,
          onClear: onClearHistory,
          onRemove: onRemoveHistory,
          onSelect: onSelectHistory,
        );
      }
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_rounded,
                size: 44,
                color: colorScheme.onSurface.withValues(alpha: 0.25),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.tr('searchYourLibrary'),
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (currentState is SearchLoading && currentState.previousResult == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (currentState is SearchError) {
      return EmptyStateView(
        icon: Icons.error_outline_rounded,
        title: l10n.tr('error'),
        subtitle: l10n.tr('searchFailed'),
        action: FilledButton.tonalIcon(
          onPressed: () => onRetryQuery(query),
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: Text(l10n.tr('retry')),
        ),
      );
    }

    final isUpdating = currentState is SearchLoading;
    final result = switch (currentState) {
      SearchLoaded(:final searchResult) => searchResult,
      SearchLoading(:final previousResult) => previousResult,
      _ => null,
    };
    if (result == null) {
      return const SizedBox.shrink();
    }
    final completedQuery = switch (currentState) {
      SearchLoaded(:final query) when query.isNotEmpty => query,
      SearchLoading(:final query) when query.isNotEmpty => query,
      _ => query.trim(),
    };

    final isEmpty =
        result.songs.isEmpty &&
        result.albums.isEmpty &&
        result.artists.isEmpty &&
        result.genres.isEmpty;

    if (isEmpty && !isUpdating) {
      return EmptyStateView(
        icon: Icons.search_off_rounded,
        title: '${l10n.tr('noMatchesFor')} "$completedQuery"',
      );
    }

    final filterChips = <(SearchFilter, String)>[
      (SearchFilter.all, l10n.tr('all')),
      if (result.songs.isNotEmpty)
        (SearchFilter.songs, '${l10n.tr('songs')} (${result.songs.length})'),
      if (result.albums.isNotEmpty)
        (SearchFilter.albums, '${l10n.tr('albums')} (${result.albums.length})'),
      if (result.artists.isNotEmpty)
        (
          SearchFilter.artists,
          '${l10n.tr('artists')} (${result.artists.length})',
        ),
      if (result.genres.isNotEmpty)
        (SearchFilter.genres, '${l10n.tr('genres')} (${result.genres.length})'),
    ];

    final activeFilter = filterChips.any((c) => c.$1 == filter)
        ? filter
        : SearchFilter.all;
    final showSongs =
        result.songs.isNotEmpty &&
        (activeFilter == SearchFilter.all ||
            activeFilter == SearchFilter.songs);
    final showAlbums =
        result.albums.isNotEmpty &&
        (activeFilter == SearchFilter.all ||
            activeFilter == SearchFilter.albums);
    final showArtists =
        result.artists.isNotEmpty &&
        (activeFilter == SearchFilter.all ||
            activeFilter == SearchFilter.artists);
    final showGenres =
        result.genres.isNotEmpty &&
        (activeFilter == SearchFilter.all ||
            activeFilter == SearchFilter.genres);

    return CustomScrollView(
      controller: scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      physics: const BouncingScrollPhysics(),
      slivers: [
        if (filterChips.length > 2)
          SliverToBoxAdapter(
            child: SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                itemCount: filterChips.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final (filter, label) = filterChips[index];
                  final selected = filter == activeFilter;
                  return ChoiceChip(
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    showCheckmark: false,
                    selected: selected,
                    label: Text(label),
                    selectedColor: colorScheme.primary,
                    backgroundColor: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    side: BorderSide.none,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      onFilterChanged(filter);
                      onResetScroll();
                    },
                  );
                },
              ),
            ),
          ),
        if (showSongs) ...[
          Builder(
            builder: (context) {
              final cap =
                  activeFilter == SearchFilter.all &&
                      filterChips.length > 2 &&
                      result.songs.length > 5
                  ? 5
                  : result.songs.length;
              return _sectionHeader(
                context,
                l10n.tr('songs'),
                onShowAll: cap < result.songs.length
                    ? () {
                        onFilterChanged(SearchFilter.songs);
                        onResetScroll();
                      }
                    : null,
              );
            },
          ),
          SliverFixedExtentList(
            itemExtent: SongRowMetrics.extent(context),
            delegate: SliverChildBuilderDelegate(
              (context, index) => RepaintBoundary(
                child: Listener(
                  onPointerDown: (_) => onSaveSearchTerm(query),
                  child: SongListTile(
                    song: result.songs[index],
                    songs: result.songs,
                  ),
                ),
              ),
              childCount:
                  activeFilter == SearchFilter.all &&
                      filterChips.length > 2 &&
                      result.songs.length > 5
                  ? 5
                  : result.songs.length,
              addAutomaticKeepAlives: false,
            ),
          ),
        ],
        if (showAlbums) ...[
          _sectionHeader(
            context,
            l10n.tr('albums'),
            onShowAll:
                activeFilter == SearchFilter.all &&
                    filterChips.length > 2 &&
                    result.albums.length > 5
                ? () {
                    onFilterChanged(SearchFilter.albums);
                    onResetScroll();
                  }
                : null,
          ),
          SliverList.builder(
            itemCount:
                activeFilter == SearchFilter.all &&
                    filterChips.length > 2 &&
                    result.albums.length > 5
                ? 5
                : result.albums.length,
            itemBuilder: (context, index) {
              final album = result.albums[index];
              return ListTile(
                dense: true,
                leading: CachedArtwork(
                  id: album.id,
                  type: ArtworkKind.album,
                  size: 40,
                  decodeSize: 96,
                  borderRadius: 8,
                  placeholderIcon: Icons.album_rounded,
                ),
                title: Text(
                  album.album,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
                subtitle: Text(
                  album.artist ?? l10n.tr('unknown'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () {
                  onSaveSearchTerm(query);
                  Navigator.of(context)
                      .pushNamed(AppRouter.albumRoute, arguments: album);
                },
              );
            },
          ),
        ],
        if (showArtists) ...[
          _sectionHeader(context, l10n.tr('artists')),
          SliverList.builder(
            itemCount: result.artists.length,
            itemBuilder: (context, index) {
              final artist = result.artists[index];
              return ListTile(
                dense: true,
                leading: CachedArtwork(
                  id: artist.id,
                  type: ArtworkKind.artist,
                  size: 40,
                  decodeSize: 96,
                  borderRadius: 20,
                  placeholderIcon: Icons.person_rounded,
                ),
                title: Text(
                  artist.artist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
                subtitle: Text(
                  '${artist.numberOfTracks ?? 0} ${l10n.tr((artist.numberOfTracks ?? 0) == 1 ? 'songSingular' : 'songPlural')}',
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () {
                  onSaveSearchTerm(query);
                  Navigator.of(context)
                      .pushNamed(AppRouter.artistRoute, arguments: artist);
                },
              );
            },
          ),
        ],
        if (showGenres) ...[
          _sectionHeader(context, AppLocalizations.of(context).tr('genres')),
          SliverList.builder(
            itemCount: result.genres.length,
            itemBuilder: (context, index) {
              final genre = result.genres[index];
              return ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 18,
                  backgroundColor: colorScheme.secondary.withValues(
                    alpha: 0.15,
                  ),
                  child: Icon(
                    Icons.category_rounded,
                    size: 18,
                    color: colorScheme.secondary,
                  ),
                ),
                title: Text(
                  genre.genre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14),
                ),
                subtitle: Text(
                  '${genre.numOfSongs} ${AppLocalizations.of(context).tr(genre.numOfSongs == 1 ? 'songSingular' : 'songPlural')}',
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () {
                  onSaveSearchTerm(query);
                  Navigator.of(context)
                      .pushNamed(AppRouter.genreRoute, arguments: genre);
                },
              );
            },
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }

  SliverToBoxAdapter _sectionHeader(
    BuildContext context,
    String title, {
    VoidCallback? onShowAll,
  }) {
    final l10n = AppLocalizations.of(context);
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
            if (onShowAll != null)
              TextButton(onPressed: onShowAll, child: Text(l10n.tr('showAll'))),
          ],
        ),
      ),
    );
  }
}
