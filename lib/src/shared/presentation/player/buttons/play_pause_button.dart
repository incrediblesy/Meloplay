import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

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
          icon: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, anim) =>
                ScaleTransition(scale: anim, child: child),
            child: Icon(
              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              key: ValueKey(isPlaying),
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
