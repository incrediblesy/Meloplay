import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/shared/sheets/sleep_timer_dialog.dart';
import 'package:meloplay/src/core/shared/sheets/track_info_sheet.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/config/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/player/presentation/widgets/playback_speed_sheet.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_dock_action.dart';
class PlayerUtilityDock extends StatelessWidget {
  const PlayerUtilityDock({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.showLyrics,
    required this.speedOptions,
    required this.onToggleLyrics,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool showLyrics;
  final List<double> speedOptions;
  final VoidCallback onToggleLyrics;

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
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: ThemeColors.cardSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: PlayerDockAction(
              icon: showLyrics ? Icons.lyrics_rounded : Icons.lyrics_outlined,
              label: l10n.tr('lyrics'),
              isActive: showLyrics,
              onTap: () {
                HapticFeedback.selectionClick();
                onToggleLyrics();
              },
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
          Expanded(
            child: PlayerDockAction(
              icon: Icons.info_outline_rounded,
              label: l10n.tr('info'),
              onTap: () {
                if (songModel != null) showTrackInfoSheet(context, songModel!);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact clickable preview of the next track in queue.
