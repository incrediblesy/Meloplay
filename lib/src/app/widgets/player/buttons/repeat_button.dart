import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class RepeatButton extends StatelessWidget {
  const RepeatButton({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return BlocSelector<PlayerBloc, PlayerState, LoopMode>(
      selector: (state) => state.loopMode,
      builder: (context, mode) {
        final isActive = mode != LoopMode.off;
        final nextMode = switch (mode) {
          LoopMode.off => LoopMode.all,
          LoopMode.all => LoopMode.one,
          LoopMode.one => LoopMode.off,
        };
        final tooltip = switch (mode) {
          LoopMode.off => l10n.tr('repeatOff'),
          LoopMode.all => l10n.tr('repeatAll'),
          LoopMode.one => l10n.tr('repeatOne'),
        };

        return Semantics(
          button: true,
          toggled: isActive,
          label: tooltip,
          child: IconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              context.read<PlayerBloc>().add(PlayerSetLoopMode(nextMode));
            },
            icon: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  mode == LoopMode.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  size: AppSizing.size26,
                  color: isActive
                      ? colorScheme.primary
                      : colorScheme.onSurface.withValues(alpha: 0.55),
                ),
                if (isActive)
                  Container(
                    width: AppSizing.barThickness,
                    height: AppSizing.barThickness,
                    margin: const EdgeInsets.only(top: AppSpacing.hairline),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colorScheme.primary,
                    ),
                  ),
              ],
            ),
            tooltip: tooltip,
          ),
        );
      },
    );
  }
}
