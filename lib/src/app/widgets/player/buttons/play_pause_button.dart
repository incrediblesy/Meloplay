import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

class PlayPauseButton extends StatelessWidget {
  const PlayPauseButton({
    super.key,
    this.width = 28,
    this.color,
    this.padding,
    this.constraints,
  });

  final double width;
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final BoxConstraints? constraints;

  @override
  Widget build(BuildContext context) {
    final iconColor = color ?? Theme.of(context).colorScheme.onSurface;
    return BlocSelector<PlayerBloc, PlayerState, bool>(
      selector: (state) => state.isPlaying,
      builder: (context, isPlaying) {
        return IconButton(
          padding: padding,
          constraints: constraints,
          onPressed: () {
            HapticFeedback.lightImpact();
            context.read<PlayerBloc>().add(
              isPlaying ? PlayerPause() : PlayerPlay(),
            );
          },
          icon: TweenAnimationBuilder<double>(
            key: ValueKey(isPlaying),
            tween: Tween(begin: 0.72, end: 1.0),
            duration: AppMotion.resolve(
              context,
              const Duration(milliseconds: 100),
            ),
            builder: (_, opacity, child) =>
                Opacity(opacity: opacity, child: child),
            child: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: width + 6,
              color: iconColor,
            ),
          ),
          tooltip: AppLocalizations.of(context)
              .tr(isPlaying ? 'pause' : 'play'),
        );
      },
    );
  }
}
