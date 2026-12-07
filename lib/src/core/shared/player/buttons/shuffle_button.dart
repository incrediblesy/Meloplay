import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class ShuffleButton extends StatelessWidget {
  const ShuffleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return BlocSelector<PlayerBloc, PlayerState, bool>(
      selector: (state) => state.isShuffleEnabled,
      builder: (context, enabled) {
        return IconButton(
          onPressed: () =>
              context.read<PlayerBloc>().add(PlayerSetShuffle(!enabled)),
          icon: Icon(
            Icons.shuffle_rounded,
            color: enabled
                ? colorScheme.primary
                : colorScheme.onSurface.withValues(alpha: 0.55),
          ),
          iconSize: 24,
          tooltip: AppLocalizations.of(context).tr('shuffle'),
        );
      },
    );
  }
}
