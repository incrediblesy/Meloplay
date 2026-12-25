import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/widgets/player/buttons/next_button.dart';
import 'package:meloplay/src/app/widgets/player/buttons/play_pause_button.dart';
import 'package:meloplay/src/app/widgets/player/buttons/previous_button.dart';
import 'package:meloplay/src/app/widgets/player/buttons/repeat_button.dart';
import 'package:meloplay/src/app/widgets/player/buttons/shuffle_button.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class PlayerControlsRow extends StatelessWidget {
  const PlayerControlsRow({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    Widget row(double playSize) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SizedBox(
          width: AppSizing.size48,
          height: AppSizing.size48,
          child: Center(child: ShuffleButton()),
        ),
        const SizedBox(
          width: AppSizing.size48,
          height: AppSizing.size48,
          child: Center(child: PreviousButton()),
        ),
        Container(
          width: playSize,
          height: playSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary,
          ),
          child: PlayPauseButton(
            width: AppSizing.size28,
            color: colorScheme.onPrimary,
            padding: EdgeInsets.zero,
            constraints: BoxConstraints.tightFor(
              width: playSize,
              height: playSize,
            ),
          ),
        ),
        const SizedBox(
          width: AppSizing.size48,
          height: AppSizing.size48,
          child: Center(child: NextButton()),
        ),
        const SizedBox(
          width: AppSizing.size48,
          height: AppSizing.size48,
          child: Center(child: RepeatButton()),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 264) return row(72);
        if (constraints.maxWidth >= 256) return row(64);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: AppSizing.size256, child: row(64)),
        );
      },
    );
  }
}
