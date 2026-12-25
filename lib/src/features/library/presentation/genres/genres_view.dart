import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/app/widgets/songs/collection_actions.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/features/library/presentation/collection_grid_metrics.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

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

  @override
  void initState() {
    super.initState();
    if (AppScope.maybe<AppPreferences>(context) != null) {
      final sortIdx = AppScope.require<AppPreferences>(context)
          .getOrDefault<int>(PreferenceKey.genresSort, 0);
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
        if (AppScope.maybe<AppPreferences>(context) != null) {
          unawaited(
            AppScope.require<AppPreferences>(context)
                .set(PreferenceKey.genresSort, value.index),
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
          return const AppLoadingView();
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
          child: CustomScrollView(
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
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.lg,
                ),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(14) / 14;
                    return SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount:
                            CollectionGridMetrics.genreCrossAxisCount(
                              constraints.crossAxisExtent + 2 * AppSpacing.md,
                              textScale: scale,
                            ),
                        mainAxisExtent: CollectionGridMetrics.genreTileExtent(
                          scale,
                        ),
                        mainAxisSpacing: AppSpacing.sm,
                        crossAxisSpacing: AppSpacing.smMd,
                      ),
                      itemCount: genres.length,
                      itemBuilder: (context, index) => _GenreTile(
                        key: ValueKey(genres[index].id),
                        genre: genres[index],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GenreTile extends StatelessWidget {
  const _GenreTile({super.key, required this.genre});

  final GenreModel genre;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accents = [colors.primary, colors.secondary, colors.tertiary];
    final accent = accents[genre.id % accents.length];
    final l10n = AppLocalizations.of(context);
    final count = genre.numOfSongs;
    final countText =
        '$count ${l10n.tr(count == 1 ? 'songSingular' : 'songPlural')}';
    return Material(
      color: Color.alphaBlend(
        accent.withValues(alpha: 0.09),
        colors.surfaceContainerLow,
      ),
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            Navigator.of(context)
                .pushNamed(AppRouter.genreRoute, arguments: genre),
        onLongPress: () => showCollectionActionsSheet(
          context: context,
          title: genre.genre,
          subtitle: countText,
          fetchSongs: () =>
              context.read<LibraryBloc>().repository.getSongsByGenre(genre.id),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.smMd),
          child: Row(
            children: [
              Container(
                width: AppSizing.accentBarWidth,
                height: AppSizing.size24,
                color: accent,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      genre.genre,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      countText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
