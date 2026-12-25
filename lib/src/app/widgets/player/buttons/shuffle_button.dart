import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class ShuffleButton extends StatelessWidget {
  const ShuffleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return BlocSelector<PlayerBloc, PlayerState, bool>(
      selector: (state) => state.isShuffleEnabled,
      builder: (context, enabled) {
        final label = AppLocalizations.of(context).tr('shuffle');
        return Semantics(
          button: true,
          toggled: enabled,
          label: label,
          child: IconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              context.read<PlayerBloc>().add(PlayerSetShuffle(!enabled));
            },
            icon: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.shuffle_rounded,
                  size: AppSizing.size24,
                  color: enabled
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.55),
                ),
                if (enabled)
                  Container(
                    width: AppSizing.barThickness,
                    height: AppSizing.barThickness,
                    margin: const EdgeInsets.only(top: AppSpacing.xxs),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colorScheme.primary,
                    ),
                  ),
              ],
            ),
            tooltip: label,
          ),
        );
      },
    );
  }
}
