import 'dart:async';

import 'package:meloplay/src/features/library/presentation/artists/artist_browse_items.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/shared/media/presentation/collections/collection_browse_layout.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/library/presentation/collection_grid_metrics.dart';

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
    final bloc = context.read<LibraryBloc>();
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
    return BlocBuilder<LibraryBloc, LibraryState>(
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
              context.read<LibraryBloc>().add(
                GetArtistsEvent(forceRefresh: true),
              );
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
            context.read<LibraryBloc>().add(
              GetArtistsEvent(forceRefresh: true),
            );
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final textScaler = MediaQuery.textScalerOf(context);
              final crossAxisCount = CollectionGridMetrics.crossAxisCount(
                constraints.maxWidth,
                textScale: textScaler.scale(14) / 14,
              );
              final cellWidth =
                  (constraints.maxWidth - 32 - 16 * (crossAxisCount - 1)) /
                  crossAxisCount;
              final gridItemExtent = CollectionGridMetrics.artworkItemExtent(
                artworkWidth: cellWidth,
                textScaler: textScaler,
              );
              final titleLineHeight = textScaler.scale(14);
              final subtitleLineHeight = textScaler.scale(12);
              final listExtent =
                  (16 + 52 + titleLineHeight + subtitleLineHeight + 2.5)
                      .clamp(70.0, 140.0)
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
                  if (sl.isRegistered<AppStorage>()) {
                    unawaited(
                      sl<AppStorage>().setValue(
                        HiveBox.artistsGridViewKey,
                        next,
                      ),
                    );
                  }
                },
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16,
                mainAxisSpacing: 20,
                gridItemExtent: gridItemExtent,
                listItemExtent: listExtent,
                itemCount: artists.length,
                gridItemBuilder: (context, index) => RepaintBoundary(
                  child: ArtistBrowseCard(artist: artists[index]),
                ),
                listItemBuilder: (context, index) => RepaintBoundary(
                  child: ArtistBrowseListTile(artist: artists[index]),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
