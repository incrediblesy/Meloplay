import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';

/// Shared fixed extent for [SongListTile] consumers using lazy fixed lists.
class SongRowMetrics {
  const SongRowMetrics._();

  static double extent(BuildContext context) {
    final density = _density(context);
    final base = switch (density) {
      DensityLevel.compact => 60.0,
      DensityLevel.comfortable => 68.0,
      DensityLevel.spacious => 82.0,
    };
    final artwork = switch (density) {
      DensityLevel.compact => 44.0,
      DensityLevel.comfortable => 48.0,
      DensityLevel.spacious => 52.0,
    };
    final verticalChrome = switch (density) {
      DensityLevel.compact => 10.0,
      DensityLevel.comfortable => 18.0,
      DensityLevel.spacious => 26.0,
    };
    final scale = MediaQuery.textScalerOf(context);
    final scaledText = scale.scale(30);
    final artworkExtent = artwork + verticalChrome;
    final textExtent = scaledText + verticalChrome;
    return math.max(base, math.max(artworkExtent, textExtent));
  }

  static DensityLevel _density(BuildContext context) {
    try {
      return context.select<ThemeBloc, DensityLevel>(
        (bloc) => bloc.state.densityLevel,
      );
    } catch (_) {
      return DensityLevel.comfortable;
    }
  }
}
