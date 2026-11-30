import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class RepeatButton extends StatelessWidget {
  const RepeatButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return BlocSelector<PlayerBloc, PlayerState, LoopMode>(
      selector: (state) => state.loopMode,
      builder: (context, mode) {
        final isActive = mode != LoopMode.off;
        final nextMode = switch (mode) {
          LoopMode.off => LoopMode.all,
          LoopMode.all => LoopMode.one,
          LoopMode.one => LoopMode.off,
        };

        return IconButton(
          onPressed: () =>
              context.read<PlayerBloc>().add(PlayerSetLoopMode(nextMode)),
          icon: Icon(
            mode == LoopMode.one
                ? Icons.repeat_one_rounded
                : Icons.repeat_rounded,
            color: isActive
                ? colorScheme.primary
                : colorScheme.onSurface.withValues(alpha: 0.55),
          ),
          iconSize: 26,
          tooltip: AppLocalizations.of(context).tr('repeat'),
        );
      },
    );
  }
}
