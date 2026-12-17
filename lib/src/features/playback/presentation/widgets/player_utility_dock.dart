import 'dart:math' as math;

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
import 'package:meloplay/src/shared/presentation/sheets/track_info_sheet.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// A consistent row of secondary player actions with 48dp touch targets.
class PlayerUtilityDock extends StatelessWidget {
  const PlayerUtilityDock({
    super.key,
    required this.showLyrics,
    required this.speedOptions,
    required this.onToggleLyrics,
    required this.song,
    required this.gutter,
  });

  final bool showLyrics;
  final List<double> speedOptions;
  final VoidCallback onToggleLyrics;
  final SongModel? song;
  final double gutter;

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
          label: '${speed == speed.roundToDouble() ? speed.toInt() : speed}×',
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
          isActive: playerEqualizerEnabled(state),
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
        icon: Icons.info_outline_rounded,
        label: l10n.tr('info'),
        onTap: song == null ? null : () => showTrackInfoSheet(context, song!),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final totalGaps = gap * (actions.length - 1);
        final contentWidth = constraints.maxWidth - 2 * gutter;
        final minActionWidth = math.max(
          76.0,
          76 * MediaQuery.textScalerOf(context).scale(11) / 11,
        );
        final fits =
            minActionWidth * actions.length + totalGaps <= contentWidth;
        final actionWidth = fits
            ? (contentWidth - totalGaps) / actions.length
            : minActionWidth;
        final row = Row(
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            for (final action in actions)
              SizedBox(width: actionWidth, child: action),
          ],
        );
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: fits
              ? EdgeInsets.symmetric(horizontal: gutter)
              : EdgeInsetsDirectional.only(start: gutter),
          child: row,
        );
      },
    );
  }
}

bool playerEqualizerEnabled(EqualizerState state) {
  if (state.status == EqualizerStatus.loaded) return state.enabled;
  if (sl.isRegistered<AppStorage>()) {
    return sl<AppStorage>().getValue<bool>(
      HiveBox.equalizerEnabledKey,
      defaultValue: false,
    );
  }
  return false;
}
