import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/playback_speed_sheet.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_dock_action.dart';
import 'package:meloplay/src/shared/presentation/sheets/sleep_timer_dialog.dart';

/// A consistent row of secondary player actions with 48dp touch targets.
class PlayerUtilityDock extends StatelessWidget {
  const PlayerUtilityDock({
    super.key,
    required this.showLyrics,
    required this.speedOptions,
    required this.onToggleLyrics,
  });

  final bool showLyrics;
  final List<double> speedOptions;
  final VoidCallback onToggleLyrics;

  bool _isEqEnabled(EqualizerState state) {
    if (state.status == EqualizerStatus.loaded) return state.enabled;
    if (sl.isRegistered<AppStorage>()) {
      return sl<AppStorage>().getValue<bool>(
        HiveBox.equalizerEnabledKey,
        defaultValue: false,
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actions = <Widget>[
      PlayerDockAction(
        icon: showLyrics ? Icons.lyrics_rounded : Icons.lyrics_outlined,
        label: l10n.tr('lyrics'),
        isActive: showLyrics,
        onTap: onToggleLyrics,
      ),
      BlocSelector<PlayerBloc, PlayerState, double>(
        selector: (state) => state.speed,
        builder: (context, speed) => PlayerDockAction(
          icon: Icons.speed_rounded,
          label: speed == 1.0 ? '1x' : '${speed}x',
          isActive: speed != 1.0,
          onTap: () => showPlaybackSpeedSheet(
            context,
            currentSpeed: speed,
            speedOptions: speedOptions,
          ),
        ),
      ),
      BlocBuilder<EqualizerCubit, EqualizerState>(
        builder: (context, state) => PlayerDockAction(
          icon: Icons.equalizer_rounded,
          label: l10n.tr('eq'),
          isActive: _isEqEnabled(state),
          onTap: () =>
              Navigator.of(context).pushNamed(AppRouter.equalizerRoute),
        ),
      ),
      BlocSelector<PlayerBloc, PlayerState, bool>(
        selector: (state) => state.isSleepTimerActive,
        builder: (context, isActive) => PlayerDockAction(
          icon: isActive ? Icons.bedtime_rounded : Icons.bedtime_outlined,
          label: l10n.tr('timer'),
          isActive: isActive,
          onTap: () => showSleepTimerSheet(context),
        ),
      ),
      PlayerDockAction(
        icon: Icons.queue_music_rounded,
        label: l10n.tr('playQueue'),
        onTap: () => Navigator.of(context).pushNamed(AppRouter.queueRoute),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final rowWidth = constraints.maxWidth < actions.length * 48
            ? actions.length * 48.0
            : constraints.maxWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: rowWidth == constraints.maxWidth
              ? const NeverScrollableScrollPhysics()
              : null,
          child: SizedBox(
            width: rowWidth,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final action in actions)
                  SizedBox(width: 48, height: 48, child: action),
              ],
            ),
          ),
        );
      },
    );
  }
}
