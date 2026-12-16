import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/next_button.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/play_pause_button.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/previous_button.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/repeat_button.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/shuffle_button.dart';

class PlayerControlsRow extends StatelessWidget {
  const PlayerControlsRow({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final row = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SizedBox(
          width: 48,
          height: 48,
          child: Center(child: ShuffleButton()),
        ),
        const SizedBox(
          width: 48,
          height: 48,
          child: Center(child: PreviousButton()),
        ),
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary,
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(alpha: 0.34),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Center(
            child: PlayPauseButton(width: 26, color: colorScheme.onPrimary),
          ),
        ),
        const SizedBox(
          width: 48,
          height: 48,
          child: Center(child: NextButton()),
        ),
        const SizedBox(
          width: 48,
          height: 48,
          child: Center(child: RepeatButton()),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 256) return row;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: 256, child: row),
        );
      },
    );
  }
}
