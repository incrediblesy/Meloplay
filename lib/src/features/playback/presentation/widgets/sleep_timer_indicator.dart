import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Pill badge displaying active sleep timer countdown with a cancel button.
/// Runs a local 1-second ticker only while mounted and a deadline is active.
class SleepTimerIndicator extends StatefulWidget {
  const SleepTimerIndicator({super.key});

  @override
  State<SleepTimerIndicator> createState() => _SleepTimerIndicatorState();
}

class _SleepTimerIndicatorState extends State<SleepTimerIndicator> {
  Timer? _uiTick;
  DateTime? _trackedEndsAt;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _syncTicker());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  void _syncTicker() {
    final state = context.read<PlayerBloc>().state;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final visible =
        ModalRoute.isCurrentOf(context) != false &&
        TickerMode.valuesOf(context).enabled &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
    final endsAt =
        visible && state.isSleepTimerActive && !state.sleepAtEndOfTrack
        ? state.sleepTimerEndsAt
        : null;
    if (endsAt == _trackedEndsAt) return;
    _trackedEndsAt = endsAt;
    _uiTick?.cancel();
    _uiTick = null;
    if (endsAt != null) {
      _uiTick = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!endsAt.isAfter(DateTime.now())) timer.cancel();
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _uiTick?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return BlocConsumer<PlayerBloc, PlayerState>(
      listenWhen: (prev, curr) =>
          prev.isSleepTimerActive != curr.isSleepTimerActive ||
          prev.sleepAtEndOfTrack != curr.sleepAtEndOfTrack ||
          prev.sleepTimerEndsAt != curr.sleepTimerEndsAt,
      listener: (_, _) => _syncTicker(),
      buildWhen: (prev, curr) =>
          prev.isSleepTimerActive != curr.isSleepTimerActive ||
          prev.sleepAtEndOfTrack != curr.sleepAtEndOfTrack ||
          prev.sleepTimerEndsAt != curr.sleepTimerEndsAt ||
          prev.sleepTimerRemaining != curr.sleepTimerRemaining,
      builder: (context, state) {
        final remaining = state.effectiveSleepTimerRemaining;
        if (!state.isSleepTimerActive ||
            (!state.sleepAtEndOfTrack && remaining == null)) {
          return const SizedBox.shrink();
        }

        final String label;
        if (state.sleepAtEndOfTrack) {
          label = '${l10n.tr('sleepTimer')}: ${l10n.tr('endOfTrack')}';
        } else {
          final minutes = remaining!.inMinutes;
          final seconds = remaining.inSeconds.remainder(60);
          label =
              '${l10n.tr('sleepTimer')}: ${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
        }

        return Container(
          padding: const EdgeInsets.only(left: AppSpacing.mdSm),
          decoration: BoxDecoration(
            color: colorScheme.primary.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bedtime_rounded,
                size: AppSizing.size15,
                color: colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: AppSizing.font12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Semantics(
                button: true,
                label: l10n.tr('cancel'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.soft),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    context.read<PlayerBloc>().add(CancelSleepTimer());
                  },
                  child: SizedBox.square(
                    dimension: 48,
                    child: Icon(
                      Icons.close_rounded,
                      size: AppSizing.size16,
                      color: colorScheme.onSurface,
                    ),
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
