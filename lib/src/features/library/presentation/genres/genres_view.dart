import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/presentation/songs/collection_actions.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/shared/media/presentation/songs/quick_play_button.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/presentation/collection_grid_metrics.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

enum _GenreSort { nameAZ, nameZA, mostTracks }

class GenresView extends StatefulWidget {
  const GenresView({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  State<GenresView> createState() => _GenresViewState();
}

class _GenresViewState extends State<GenresView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  _GenreSort _sort = _GenreSort.nameAZ;

  String _sortLabel(AppLocalizations l10n) => switch (_sort) {
    _GenreSort.nameAZ => l10n.tr('sortNameAZ'),
    _GenreSort.nameZA => l10n.tr('sortNameZA'),
    _GenreSort.mostTracks => l10n.tr('sortMostTracks'),
  };

  static const List<Color> _palette = [
    Color(0xFF6366F1),
    Color(0xFFEC4899),
    Color(0xFF14B8A6),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFEF4444),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
  ];

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<AppStorage>()) {
      final sortIdx = sl<AppStorage>().getValue<int>(
        HiveBox.genresSortKey,
        defaultValue: 0,
      );
      if (sortIdx >= 0 && sortIdx < _GenreSort.values.length) {
        _sort = _GenreSort.values[sortIdx];
      }
    }
    final bloc = context.read<LibraryBloc>();
    if (bloc.state.genres.isEmpty) {
      bloc.add(GetGenresEvent());
    }
  }

  List<GenreModel> _sortedGenres(List<GenreModel> genres) {
    final list = List<GenreModel>.from(genres);
    switch (_sort) {
      case _GenreSort.nameAZ:
        list.sort(
          (a, b) => a.genre.toLowerCase().compareTo(b.genre.toLowerCase()),
        );
      case _GenreSort.nameZA:
        list.sort(
          (a, b) => b.genre.toLowerCase().compareTo(a.genre.toLowerCase()),
        );
      case _GenreSort.mostTracks:
        list.sort((a, b) => b.numOfSongs.compareTo(a.numOfSongs));
    }
    return list;
  }

  void _openSortSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    showCollectionSortSheet<_GenreSort>(
      context: context,
      title: l10n.tr('sortBy'),
      current: _sort,
      options: [
        CollectionSortOption(
          value: _GenreSort.nameAZ,
          label: l10n.tr('sortNameAZ'),
          icon: Icons.sort_by_alpha_rounded,
        ),
        CollectionSortOption(
          value: _GenreSort.nameZA,
          label: l10n.tr('sortNameZA'),
          icon: Icons.sort_by_alpha_rounded,
        ),
        CollectionSortOption(
          value: _GenreSort.mostTracks,
          label: l10n.tr('sortMostTracks'),
          icon: Icons.format_list_numbered_rounded,
        ),
      ],
      onSelected: (value) {
        setState(() => _sort = value);
        if (sl.isRegistered<AppStorage>()) {
          unawaited(
            sl<AppStorage>().setValue(HiveBox.genresSortKey, value.index),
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
          prev.genres != curr.genres || prev.isLoading != curr.isLoading,
      builder: (context, state) {
        if (state.isLoading && state.genres.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final l10n = AppLocalizations.of(context);
        if (state.genres.isEmpty) {
          return RefreshIndicator(
            onRefresh: () async {
              context.read<LibraryBloc>().add(
                GetGenresEvent(forceRefresh: true),
              );
            },
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: EmptyStateView(
                    icon: Icons.category_outlined,
                    title: l10n.tr('noGenres'),
                    subtitle: l10n.tr('pullToRefresh'),
                  ),
                ),
              ),
            ),
          );
        }

        final genres = _sortedGenres(state.genres);
        final summary =
            '${genres.length} ${genres.length == 1 ? l10n.tr('genreSingular') : l10n.tr('genres').toLowerCase()}';

        return RefreshIndicator(
          onRefresh: () async {
            context.read<LibraryBloc>().add(GetGenresEvent(forceRefresh: true));
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = CollectionGridMetrics.genreCrossAxisCount(
                constraints.maxWidth,
              );
              final textScale = MediaQuery.textScalerOf(context).scale(1);
              final tileExtent = CollectionGridMetrics.genreTileExtent(
                textScale,
              );
              return CustomScrollView(
                controller: widget.scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: LibrarySectionBar(
                      summary: summary,
                      sortLabel: _sortLabel(l10n),
                      onSort: () => _openSortSheet(context),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: crossAxisCount,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 10,
                        mainAxisExtent: tileExtent,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final genre = genres[index];
                          final accent =
                              _palette[genre.id.abs() % _palette.length];
                          return RepaintBoundary(
                            child: _GenreCard(genre: genre, accent: accent),
                          );
                        },
                        childCount: genres.length,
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

class _GenreCard extends StatelessWidget {
  const _GenreCard({required this.genre, required this.accent});

  final GenreModel genre;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final countText =
        '${genre.numOfSongs} ${l10n.tr(genre.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByGenre(genre.id);

    return Material(
      color: ThemeColors.surfaceSubtle(context),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            Navigator.of(context)
                .pushNamed(AppRouter.genreRoute, arguments: genre),
        onLongPress: () => showCollectionActionsSheet(
          context: context,
          title: genre.genre,
          subtitle: countText,
          fetchSongs: fetchSongs,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.graphic_eq_rounded, size: 21, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      genre.genre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      countText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: ThemeColors.onSurfaceMuted(context),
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
      ),
    );
  }
}
