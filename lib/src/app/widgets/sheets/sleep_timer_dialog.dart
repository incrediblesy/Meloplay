import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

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
  Timer? _uiTick;
  DateTime? _trackedEndsAt;

  void _syncTicker(DateTime? endsAt) {
    if (endsAt == _trackedEndsAt) return;
    _trackedEndsAt = endsAt;
    _uiTick?.cancel();
    _uiTick = null;
    if (endsAt != null) {
      _uiTick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _updateTicker(context.read<PlayerBloc>().state);
  }

  void _updateTicker(PlayerState state) => _syncTicker(
    state.isSleepTimerActive && !state.sleepAtEndOfTrack
        ? state.sleepTimerEndsAt
        : null,
  );

  @override
  void dispose() {
    _uiTick?.cancel();
    super.dispose();
  }

  static const List<Duration> _presetDurations = [
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(minutes: 45),
    Duration(hours: 1),
    Duration(minutes: 90),
    Duration(hours: 2),
  ];

  String _formatPreset(AppLocalizations l10n, Duration duration) {
    final totalMin = duration.inMinutes;
    if (totalMin < 60) {
      return '$totalMin ${l10n.tr('unitMin')}';
    }
    final hours = totalMin ~/ 60;
    final remMin = totalMin % 60;
    if (remMin == 0) {
      return '$hours ${l10n.tr('unitHr')}';
    }
    return '$hours.${(remMin * 10) ~/ 60} ${l10n.tr('unitHr')}';
  }

  String _formatCountdown(Duration remaining) {
    final safe = remaining.isNegative ? Duration.zero : remaining;
    final hours = safe.inHours;
    final minutes = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  void _selectDuration(Duration duration, String label) {
    context.read<PlayerBloc>().add(StartSleepTimer(duration));
    Navigator.of(context).pop();
    AppSnackBar.show(
      context,
      '${AppLocalizations.of(context).tr('sleepTimerSetFor')} $label',
    );
  }

  void _extendBy(Duration currentRemaining, Duration extra) {
    final l10n = AppLocalizations.of(context);
    final updated = currentRemaining + extra;
    context.read<PlayerBloc>().add(StartSleepTimer(updated));
    AppSnackBar.show(
      context,
      '${l10n.tr('sleepTimerSetFor')} ${_formatPreset(l10n, updated)}',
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

    return BlocConsumer<PlayerBloc, PlayerState>(
      listenWhen: (previous, current) =>
          previous.isSleepTimerActive != current.isSleepTimerActive ||
          previous.sleepAtEndOfTrack != current.sleepAtEndOfTrack ||
          previous.sleepTimerEndsAt != current.sleepTimerEndsAt,
      listener: (_, state) => _updateTicker(state),
      buildWhen: (prev, curr) =>
          prev.isSleepTimerActive != curr.isSleepTimerActive ||
          prev.sleepAtEndOfTrack != curr.sleepAtEndOfTrack ||
          prev.sleepTimerEndsAt != curr.sleepTimerEndsAt ||
          prev.sleepTimerRemaining != curr.sleepTimerRemaining,
      builder: (context, state) {
        final isActive = state.isSleepTimerActive;
        final isEndOfTrack = state.sleepAtEndOfTrack;
        final remaining = state.effectiveSleepTimerRemaining;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isActive && !isEndOfTrack && remaining != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: AppSpacing.smMd),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.smMd,
                  vertical: AppSpacing.smLg,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.bedtime_rounded,
                      size: AppSizing.size18,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _formatCountdown(remaining),
                        style: TextStyle(
                          fontSize: AppSizing.font16,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colorScheme.primary,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size.square(AppSizing.touchTarget),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      onPressed: () =>
                          _extendBy(remaining, const Duration(minutes: 5)),
                      child: Text('+5 ${l10n.tr('unitMin')}'),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size.square(AppSizing.touchTarget),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      onPressed: () =>
                          _extendBy(remaining, const Duration(minutes: 10)),
                      child: Text('+10 ${l10n.tr('unitMin')}'),
                    ),
                  ],
                ),
              ),
            ],
            if (isActive) ...[
              FilledButton.tonalIcon(
                onPressed: _turnOff,
                icon: const Icon(
                  Icons.timer_off_outlined,
                  size: AppSizing.size18,
                ),
                label: Text(l10n.tr('turnOffTimer')),
              ),
              const SizedBox(height: AppSpacing.smMd),
            ],
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                ActionChip(
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  avatar: Icon(
                    Icons.music_off_rounded,
                    size: AppSizing.size15,
                    color: isEndOfTrack
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.primary,
                  ),
                  label: Text(l10n.tr('endOfTrack')),
                  labelStyle: TextStyle(
                    fontSize: AppSizing.font13,
                    fontWeight: FontWeight.w600,
                    color: isEndOfTrack
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurface,
                  ),
                  backgroundColor: isEndOfTrack
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerHighest.withValues(
                          alpha: 0.45,
                        ),
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.artworkSm),
                  ),
                  onPressed: _selectEndOfTrack,
                ),
                ..._presetDurations.map((duration) {
                  final label = _formatPreset(l10n, duration);
                  return ActionChip(
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    avatar: Icon(
                      Icons.timer_outlined,
                      size: AppSizing.size15,
                      color: colorScheme.primary,
                    ),
                    label: Text(label),
                    labelStyle: TextStyle(
                      fontSize: AppSizing.font13,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                    backgroundColor: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.artworkSm),
                    ),
                    onPressed: () => _selectDuration(duration, label),
                  );
                }),
              ],
            ),
          ],
        );
      },
    );
  }
}
