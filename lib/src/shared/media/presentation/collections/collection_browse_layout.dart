import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';

/// Shared sliver composition for artwork-backed collection grids and list rows.
class CollectionBrowseLayout extends StatelessWidget {
  const CollectionBrowseLayout({
    required this.controller,
    required this.summary,
    required this.sortLabel,
    required this.isGridView,
    required this.onSort,
    required this.onToggleView,
    required this.crossAxisCount,
    required this.crossAxisSpacing,
    required this.mainAxisSpacing,
    required this.gridItemExtent,
    required this.listItemExtent,
    required this.itemCount,
    required this.gridItemBuilder,
    required this.listItemBuilder,
    super.key,
  });

  final ScrollController? controller;
  final String summary;
  final String sortLabel;
  final bool isGridView;
  final VoidCallback onSort;
  final VoidCallback onToggleView;
  final int crossAxisCount;
  final double crossAxisSpacing;
  final double mainAxisSpacing;
  final double gridItemExtent;
  final double listItemExtent;
  final int itemCount;
  final IndexedWidgetBuilder gridItemBuilder;
  final IndexedWidgetBuilder listItemBuilder;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    controller: controller,
    scrollCacheExtent: const ScrollCacheExtent.pixels(500),
    physics: const AlwaysScrollableScrollPhysics(),
    slivers: [
      SliverToBoxAdapter(
        child: LibrarySectionBar(
          summary: summary,
          sortLabel: sortLabel,
          onSort: onSort,
          isGridView: isGridView,
          onToggleView: onToggleView,
        ),
      ),
      if (isGridView)
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: crossAxisSpacing,
              mainAxisSpacing: mainAxisSpacing,
              mainAxisExtent: gridItemExtent,
            ),
            delegate: SliverChildBuilderDelegate(
              gridItemBuilder,
              childCount: itemCount,
              addAutomaticKeepAlives: false,
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
          sliver: SliverFixedExtentList(
            itemExtent: listItemExtent,
            delegate: SliverChildBuilderDelegate(
              listItemBuilder,
              childCount: itemCount,
              addAutomaticKeepAlives: false,
            ),
          ),
        ),
    ],
  );
}
