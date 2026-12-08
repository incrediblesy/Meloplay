import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/shared/layout/empty_state_view.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/search/bloc/search_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    this.embedded = false,
    this.storage,
    this.scrollController,
  });

  final bool embedded;
  final AppStorage? storage;
  final ScrollController? scrollController;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

enum _SearchFilter { all, songs, albums, artists, genres }

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  ScrollController? _ownedScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ??
      (_ownedScrollController ??= ScrollController());
  late List<String> _history;
  _SearchFilter _filter = _SearchFilter.all;

  AppStorage get _storage => widget.storage ?? sl<AppStorage>();

  @override
  void initState() {
    super.initState();
    _history = List<String>.from(
      _storage.getValue<List<dynamic>>(
        HiveBox.searchHistoryKey,
        defaultValue: const <dynamic>[],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _ownedScrollController?.dispose();
    super.dispose();
  }

  void _resetScroll() {
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
  }

  void _onQueryChanged(String value) {
    setState(() {
      if (value.trim().isEmpty) {
        _filter = _SearchFilter.all;
      }
    });
    context.read<SearchBloc>().add(SearchQueryChanged(value.trim()));
  }

  void _removeHistoryTerm(String term) {
    _history.remove(term);
    _storage.setValue(HiveBox.searchHistoryKey, _history);
    setState(() {});
  }

  void _saveSearchTerm(String term) {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return;
    _history.remove(trimmed);
    _history.insert(0, trimmed);
    if (_history.length > 10) {
      _history = _history.sublist(0, 10);
    }
    _storage.setValue(HiveBox.searchHistoryKey, _history);
    setState(() {});
  }

  void _clearHistory() {
    _history.clear();
    _storage.setValue(HiveBox.searchHistoryKey, const <String>[]);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.embedded)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              l10n.tr('search'),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, widget.embedded ? 0 : 6, 16, 8),
          child: _buildSearchField(context),
        ),
        Expanded(child: _buildResults()),
      ],
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(l10n.tr('search')),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: ThemeColors.gradient(context)),
        child: Material(type: MaterialType.transparency, child: content),
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TextField(
      controller: _controller,
      onChanged: _onQueryChanged,
      onSubmitted: _saveSearchTerm,
      textInputAction: TextInputAction.search,
      style: TextStyle(color: colorScheme.onSurface, fontSize: 14),
      decoration: InputDecoration(
        isDense: true,
        hintText: AppLocalizations.of(context).tr('searchHint'),
        hintStyle: TextStyle(
          color: colorScheme.onSurface.withValues(alpha: 0.5),
          fontSize: 14,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: colorScheme.onSurface.withValues(alpha: 0.65),
        ),
        suffixIcon: _controller.text.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _controller.clear();
                  _onQueryChanged('');
                },
                icon: const Icon(Icons.close_rounded, size: 18),
              )
            : null,
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
      ),
    );
  }

  Widget _buildResults() {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<SearchBloc, SearchState>(
      builder: (context, state) {
        final l10n = AppLocalizations.of(context);
        if (_controller.text.trim().isEmpty || state is SearchInitial) {
          if (_history.isNotEmpty) {
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l10n.tr('recentSearches'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _clearHistory,
                        child: Text(l10n.tr('clear')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _history.map((term) {
                      return InputChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        avatar: const Icon(Icons.history_rounded, size: 15),
                        label: Text(term, style: const TextStyle(fontSize: 13)),
                        deleteIcon: const Icon(Icons.close_rounded, size: 15),
                        onDeleted: () => _removeHistoryTerm(term),
                        onPressed: () {
                          _controller.value = TextEditingValue(
                            text: term,
                            selection: TextSelection.collapsed(
                              offset: term.length,
                            ),
                          );
                          _onQueryChanged(term);
                        },
                      );
                    }).toList(),
                  ),
                ],
              ),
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

        if (state is SearchLoading && state.previousResult == null) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state is SearchError) {
          return EmptyStateView(
            icon: Icons.error_outline_rounded,
            title: l10n.tr('error'),
            subtitle: state.message,
            action: FilledButton.tonalIcon(
              onPressed: () => _onQueryChanged(_controller.text),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.tr('retry')),
            ),
          );
        }

        final isUpdating = state is SearchLoading;
        final result = switch (state) {
          SearchLoaded(:final searchResult) => searchResult,
          SearchLoading(:final previousResult) => previousResult,
          _ => null,
        };
        if (result == null) {
          return const SizedBox.shrink();
        }
        final completedQuery = switch (state) {
          SearchLoaded(:final query) when query.isNotEmpty => query,
          SearchLoading(:final query) when query.isNotEmpty => query,
          _ => _controller.text.trim(),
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

        final filterChips = <(_SearchFilter, String)>[
          (_SearchFilter.all, l10n.tr('all')),
          if (result.songs.isNotEmpty)
            (
              _SearchFilter.songs,
              '${l10n.tr('songs')} (${result.songs.length})',
            ),
          if (result.albums.isNotEmpty)
            (
              _SearchFilter.albums,
              '${l10n.tr('albums')} (${result.albums.length})',
            ),
          if (result.artists.isNotEmpty)
            (
              _SearchFilter.artists,
              '${l10n.tr('artists')} (${result.artists.length})',
            ),
          if (result.genres.isNotEmpty)
            (
              _SearchFilter.genres,
              '${l10n.tr('genres')} (${result.genres.length})',
            ),
        ];

        final activeFilter = filterChips.any((c) => c.$1 == _filter)
            ? _filter
            : _SearchFilter.all;
        final showSongs =
            result.songs.isNotEmpty &&
            (activeFilter == _SearchFilter.all ||
                activeFilter == _SearchFilter.songs);
        final showAlbums =
            result.albums.isNotEmpty &&
            (activeFilter == _SearchFilter.all ||
                activeFilter == _SearchFilter.albums);
        final showArtists =
            result.artists.isNotEmpty &&
            (activeFilter == _SearchFilter.all ||
                activeFilter == _SearchFilter.artists);
        final showGenres =
            result.genres.isNotEmpty &&
            (activeFilter == _SearchFilter.all ||
                activeFilter == _SearchFilter.genres);

        return CustomScrollView(
          controller: _scrollController,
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
                          setState(() => _filter = filter);
                          _resetScroll();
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
                      activeFilter == _SearchFilter.all &&
                          filterChips.length > 2 &&
                          result.songs.length > 5
                      ? 5
                      : result.songs.length;
                  return _sectionHeader(
                    context,
                    l10n.tr('songs'),
                    onShowAll: cap < result.songs.length
                        ? () {
                            setState(() => _filter = _SearchFilter.songs);
                            _resetScroll();
                          }
                        : null,
                  );
                },
              ),
              SliverFixedExtentList(
                itemExtent: MediaQuery.textScalerOf(context)
                    .scale(AppSizing.songListExtent)
                    .clamp(AppSizing.songListExtent, 108.0),
                delegate: SliverChildBuilderDelegate(
                  (context, index) => RepaintBoundary(
                    child: Listener(
                      onPointerDown: (_) => _saveSearchTerm(_controller.text),
                      child: SongListTile(
                        song: result.songs[index],
                        songs: result.songs,
                      ),
                    ),
                  ),
                  childCount:
                      activeFilter == _SearchFilter.all &&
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
                    activeFilter == _SearchFilter.all &&
                        filterChips.length > 2 &&
                        result.albums.length > 5
                    ? () {
                        setState(() => _filter = _SearchFilter.albums);
                        _resetScroll();
                      }
                    : null,
              ),
              SliverList.builder(
                itemCount:
                    activeFilter == _SearchFilter.all &&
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
                      _saveSearchTerm(_controller.text);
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
                      _saveSearchTerm(_controller.text);
                      Navigator.of(context)
                          .pushNamed(AppRouter.artistRoute, arguments: artist);
                    },
                  );
                },
              ),
            ],
            if (showGenres) ...[
              _sectionHeader(
                context,
                AppLocalizations.of(context).tr('genres'),
              ),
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
                      _saveSearchTerm(_controller.text);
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
      },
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
