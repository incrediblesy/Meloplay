import 'package:audio_service/audio_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/presentation/sheets/sleep_timer_dialog.dart';
import 'package:meloplay/src/shared/presentation/sheets/track_info_sheet.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/playback_speed_sheet.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_dock_action.dart';

class PlayerUtilityDock extends StatelessWidget {
  const PlayerUtilityDock({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.showLyrics,
    required this.speedOptions,
    required this.onToggleLyrics,
    this.minimal = false,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool showLyrics;
  final List<double> speedOptions;
  final VoidCallback onToggleLyrics;
  final bool minimal;

  bool _isEqEnabled(EqualizerState eqState) {
    if (eqState.status == EqualizerStatus.loaded) return eqState.enabled;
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
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: minimal ? 0 : 4,
        vertical: minimal ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: minimal
            ? Colors.transparent
            : ThemeColors.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: PlayerDockAction(
              icon: showLyrics ? Icons.lyrics_rounded : Icons.lyrics_outlined,
              label: l10n.tr('lyrics'),
              isActive: showLyrics,
              onTap: onToggleLyrics,
            ),
          ),
          Expanded(
            child: BlocSelector<PlayerBloc, PlayerState, double>(
              selector: (state) => state.speed,
              builder: (context, speed) {
                return PlayerDockAction(
                  icon: Icons.speed_rounded,
                  label: speed == 1.0 ? '1x' : '${speed}x',
                  isActive: speed != 1.0,
                  onTap: () => showPlaybackSpeedSheet(
                    context,
                    currentSpeed: speed,
                    speedOptions: speedOptions,
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: BlocBuilder<EqualizerCubit, EqualizerState>(
              builder: (context, eqState) {
                final isEqActive = _isEqEnabled(eqState);
                return PlayerDockAction(
                  icon: Icons.equalizer_rounded,
                  label: l10n.tr('eq'),
                  isActive: isEqActive,
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRouter.equalizerRoute),
                );
              },
            ),
          ),
          Expanded(
            child: BlocSelector<PlayerBloc, PlayerState, bool>(
              selector: (state) => state.isSleepTimerActive,
              builder: (context, isActive) {
                return PlayerDockAction(
                  icon: isActive
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                  label: l10n.tr('timer'),
                  isActive: isActive,
                  onTap: () => showSleepTimerSheet(context),
                );
              },
            ),
          ),
          if (songModel != null)
            Expanded(
              child: PlayerDockAction(
                icon: Icons.info_outline_rounded,
                label: l10n.tr('info'),
                onTap: () => showTrackInfoSheet(context, songModel!),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact clickable preview of the next track in queue.
