import 'package:flutter/widgets.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Responsive sizing shared by Library collection grids.
abstract final class CollectionGridMetrics {
  static int crossAxisCount(double width, {double textScale = 1}) =>
      _columns(width, 96 + 36 * (textScale - 1).clamp(0, 3));

  static int genreCrossAxisCount(double width, {double textScale = 1}) =>
      _columns(width, 128 + 56 * (textScale - 1).clamp(0, 3));

  static int _columns(double width, double minimum) =>
      ((width - 2 * AppSpacing.md + AppSpacing.smMd) /
              (minimum + AppSpacing.smMd))
          .floor()
          .clamp(1, 8);

  static double genreTileExtent(double textScale) =>
      84 + 42 * (textScale - 1).clamp(0, double.infinity);

  static double artworkItemExtent({
    required double artworkWidth,
    required TextScaler textScaler,
    double metadataSpacing = 18,
  }) =>
      artworkWidth +
      textScaler.scale(14) * 2 * 1.25 +
      textScaler.scale(12) * 1.25 +
      metadataSpacing;
}
