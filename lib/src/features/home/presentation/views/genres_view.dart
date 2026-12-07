import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/shared/songs/collection_actions.dart';
import 'package:meloplay/src/core/shared/layout/empty_state_view.dart';
import 'package:meloplay/src/core/shared/layout/library_section_bar.dart';
import 'package:meloplay/src/core/shared/songs/quick_play_button.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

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
    final bloc = context.read<HomeBloc>();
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
    return BlocBuilder<HomeBloc, HomeState>(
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
              context.read<HomeBloc>().add(GetGenresEvent(forceRefresh: true));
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
            context.read<HomeBloc>().add(GetGenresEvent(forceRefresh: true));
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
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.55,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final countText =
        '${genre.numOfSongs} ${l10n.tr(genre.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';
    final topBg = isDark
        ? Color.alphaBlend(
            accent.withValues(alpha: 0.34),
            const Color(0xFF14141F),
          )
        : Color.alphaBlend(
            accent.withValues(alpha: 0.20),
            const Color(0xFFFFFFFF),
          );
    final bottomBg = isDark
        ? Color.alphaBlend(
            accent.withValues(alpha: 0.14),
            const Color(0xFF101018),
          )
        : Color.alphaBlend(
            accent.withValues(alpha: 0.08),
            const Color(0xFFF8F9FC),
          );

    Future<List<SongModel>> fetchSongs() =>
        context.read<HomeBloc>().repository.getSongsByGenre(genre.id);

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(
            context,
          ).pushNamed(AppRouter.genreRoute, arguments: genre),
          onLongPress: () => showCollectionActionsSheet(
            context: context,
            title: genre.genre,
            subtitle: countText,
            fetchSongs: fetchSongs,
          ),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [topBg, bottomBg],
              ),
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.34 : 0.24),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  right: -12,
                  bottom: -14,
                  child: Icon(
                    Icons.music_note_rounded,
                    size: 74,
                    color: accent.withValues(alpha: isDark ? 0.14 : 0.12),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.music_note_rounded,
                              size: 16,
                              color: accent,
                            ),
                          ),
                          const Spacer(),
                          QuickPlayButton(
                            iconSize: 16,
                            padding: const EdgeInsets.all(5),
                            onTap: () => playCollection(context, fetchSongs),
                          ),
                        ],
                      ),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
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
                            Text(
                              countText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurface.withValues(alpha: 0.65),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
