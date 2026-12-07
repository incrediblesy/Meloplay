import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

/// Pill badge displaying active sleep timer countdown with a cancel button.
class SleepTimerIndicator extends StatelessWidget {
  const SleepTimerIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<PlayerBloc, PlayerState>(
      builder: (context, state) {
        if (!state.isSleepTimerActive ||
            (!state.sleepAtEndOfTrack && state.sleepTimerRemaining == null)) {
          return const SizedBox.shrink();
        }

        final String label;
        if (state.sleepAtEndOfTrack) {
          label = '${l10n.tr('sleepTimer')}: ${l10n.tr('endOfTrack')}';
        } else {
          final remaining = state.sleepTimerRemaining!;
          final minutes = remaining.inMinutes;
          final seconds = remaining.inSeconds.remainder(60);
          label =
              '${l10n.tr('sleepTimer')}: ${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
        }

        return Container(
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.fromLTRB(14, 3, 6, 3),
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bedtime_rounded, size: 15, color: colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 2),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.read<PlayerBloc>().add(CancelSleepTimer());
                },
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
