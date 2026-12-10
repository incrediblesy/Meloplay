import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/library/presentation/collection_grid_metrics.dart';

void main() {
  group('CollectionGridMetrics', () {
    test('uses three columns at phone and tablet widths', () {
      expect(CollectionGridMetrics.crossAxisCount(360), 3);
      expect(CollectionGridMetrics.crossAxisCount(720), 3);
      expect(CollectionGridMetrics.crossAxisCount(900), 4);
    });

    test('uses compact genre tile columns and scales their height', () {
      expect(CollectionGridMetrics.genreCrossAxisCount(360), 1);
      expect(CollectionGridMetrics.genreCrossAxisCount(720), 2);
      expect(
        CollectionGridMetrics.genreTileExtent(2),
        greaterThan(CollectionGridMetrics.genreTileExtent(1)),
      );
    });

    test('keeps artwork square and reserves scale-aware metadata height', () {
      const artworkWidth = 112.0;
      final normal = CollectionGridMetrics.artworkItemExtent(
        artworkWidth: artworkWidth,
        textScaler: TextScaler.noScaling,
      );
      final enlarged = CollectionGridMetrics.artworkItemExtent(
        artworkWidth: artworkWidth,
        textScaler: const TextScaler.linear(2),
      );

      expect(normal, greaterThan(artworkWidth));
      expect(enlarged, greaterThan(normal));
      expect(normal - artworkWidth, closeTo(83.0, 0.01));
    });
  });
}
