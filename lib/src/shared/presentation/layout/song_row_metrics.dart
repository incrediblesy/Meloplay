import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';

/// Shared fixed extent for [SongListTile] consumers using lazy fixed lists.
class SongRowMetrics {
  const SongRowMetrics._(
    this.artwork,
    this.outerPadding,
    this.innerPadding,
    this.height,
  );

  final double artwork;
  final double outerPadding;
  final double innerPadding;
  final double height;

  static const titleSize = 15.0;
  static const subtitleSize = 13.0;
  static const lineHeight = 1.2;
  static const textGap = 2.0;

  static double extent(BuildContext context) => of(context).height;

  static SongRowMetrics of(BuildContext context) {
    final density = context.select<ThemeBloc?, DensityLevel>(
      (bloc) => bloc?.state.densityLevel ?? DensityLevel.comfortable,
    );
    final (artwork, outer, inner) = switch (density) {
      DensityLevel.compact => (44.0, 1.0, 5.0),
      DensityLevel.comfortable => (46.0, 2.0, 7.0),
      DensityLevel.spacious => (52.0, 3.5, 11.5),
    };
    final scale = MediaQuery.textScalerOf(context);
    final textExtent =
        (scale.scale(titleSize) * lineHeight).ceil() +
        (scale.scale(subtitleSize) * lineHeight).ceil() +
        textGap;
    final height =
        math.max(48.0, math.max(artwork, textExtent)) + 2 * (outer + inner);
    return SongRowMetrics._(artwork, outer, inner, height);
  }
}
