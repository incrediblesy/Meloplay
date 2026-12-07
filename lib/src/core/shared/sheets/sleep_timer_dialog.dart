import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

/// Opens the Sleep Timer sheet using the shared [showAppBottomSheet] chrome.
Future<void> showSleepTimerSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('sleepTimer'),
    subtitle: l10n.tr('sleepTimerSheetSub'),
    builder: (_) => const SleepTimerDialog(),
  );
}

class SleepTimerDialog extends StatefulWidget {
  const SleepTimerDialog({super.key});

  @override
  State<SleepTimerDialog> createState() => _SleepTimerDialogState();
}

class _SleepTimerDialogState extends State<SleepTimerDialog> {
  static const List<(String, Duration)> _presets = [
    ('5 min', Duration(minutes: 5)),
    ('10 min', Duration(minutes: 10)),
    ('15 min', Duration(minutes: 15)),
    ('30 min', Duration(minutes: 30)),
    ('45 min', Duration(minutes: 45)),
    ('1 hour', Duration(hours: 1)),
    ('1.5 hours', Duration(minutes: 90)),
    ('2 hours', Duration(hours: 2)),
  ];

  void _selectDuration(Duration duration, String label) {
    context.read<PlayerBloc>().add(StartSleepTimer(duration));
    Navigator.of(context).pop();
    AppSnackBar.show(
      context,
      '${AppLocalizations.of(context).tr('sleepTimerSetFor')} $label',
    );
  }

  void _selectEndOfTrack() {
    final l10n = AppLocalizations.of(context);
    context.read<PlayerBloc>().add(const StartSleepTimerEndOfTrack());
    Navigator.of(context).pop();
    AppSnackBar.show(
      context,
      '${l10n.tr('sleepTimerSetFor')} ${l10n.tr('endOfTrack')}',
    );
  }

  void _turnOff() {
    context.read<PlayerBloc>().add(CancelSleepTimer());
    Navigator.of(context).pop();
    AppSnackBar.show(context, AppLocalizations.of(context).tr('sleepTimerOff'));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final isActive = context.select(
      (PlayerBloc bloc) => bloc.state.isSleepTimerActive,
    );
    final isEndOfTrack = context.select(
      (PlayerBloc bloc) => bloc.state.sleepAtEndOfTrack,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              avatar: Icon(
                Icons.music_off_rounded,
                size: 15,
                color: isEndOfTrack
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.primary,
              ),
              label: Text(l10n.tr('endOfTrack')),
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isEndOfTrack
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurface,
              ),
              backgroundColor: isEndOfTrack
                  ? colorScheme.primaryContainer
                  : colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              onPressed: _selectEndOfTrack,
            ),
            ..._presets.map((preset) {
              final (label, duration) = preset;
              return ActionChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                avatar: Icon(
                  Icons.timer_outlined,
                  size: 15,
                  color: colorScheme.primary,
                ),
                label: Text(label),
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface,
                ),
                backgroundColor: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
                onPressed: () => _selectDuration(duration, label),
              );
            }),
          ],
        ),
        if (isActive) ...[
          const SizedBox(height: 14),
          FilledButton.tonalIcon(
            onPressed: _turnOff,
            icon: const Icon(Icons.timer_off_outlined, size: 18),
            label: Text(l10n.tr('turnOffTimer')),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
