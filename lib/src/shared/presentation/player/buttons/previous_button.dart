import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

class PreviousButton extends StatelessWidget {
  const PreviousButton({super.key, this.iconSize = 36});

  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: () {
        HapticFeedback.selectionClick();
        context.read<PlayerBloc>().add(const PlayerPrevious());
      },
      icon: Icon(
        Icons.skip_previous_rounded,
        size: iconSize,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      tooltip: AppLocalizations.of(context).tr('previous'),
    );
  }
}
