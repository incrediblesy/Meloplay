import 'package:flutter/widgets.dart';

/// Responsive sizing shared by artwork-led Library collection grids.
abstract final class CollectionGridMetrics {
  static int crossAxisCount(double maxWidth) => maxWidth >= 900 ? 4 : 3;

  static int genreCrossAxisCount(double maxWidth) => maxWidth >= 600 ? 2 : 1;

  static double genreTileExtent(double textScale) =>
      (68 + 30 * textScale).clamp(88.0, 136.0).toDouble();

  static double artworkItemExtent({
    required double artworkWidth,
    required TextScaler textScaler,
    double metadataSpacing = 18,
  }) {
    final titleLineHeight = textScaler.scale(14) * 1.25;
    final subtitleLineHeight = textScaler.scale(12) * 1.25;
    final metadataHeight =
        titleLineHeight * 2 + subtitleLineHeight * 2 + metadataSpacing;
    return artworkWidth + metadataHeight;
  }
}
