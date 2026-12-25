import 'package:audio_service/audio_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/playback_speed_sheet.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_artwork_stage.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_controls_row.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_dock_action.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_style_sheet.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_track_header.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_utility_dock.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/sleep_timer_indicator.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/widgets/player/seek_bar.dart';
import 'package:meloplay/src/app/widgets/sheets/sleep_timer_dialog.dart';
import 'package:meloplay/src/shared/presentation/sheets/track_info_sheet.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_lyrics_builder.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/favorite_dock_action.dart';

enum _PlaybackOption { speed, equalizer, timer, info, style }

class MinimalPlayerBody extends StatelessWidget {
  const MinimalPlayerBody({
    super.key,
    required this.mediaItem,
    required this.song,
    required this.showLyrics,
    required this.onToggleLyrics,
    required this.speedOptions,
    this.lyricsBuilder,
  });

  final MediaItem mediaItem;
  final SongModel? song;
  final bool showLyrics;
  final VoidCallback onToggleLyrics;
  final List<double> speedOptions;
  final PlayerLyricsBuilder? lyricsBuilder;

  Future<void> _showOptions(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final player = context.read<PlayerBloc>();
    final equalizer = context.read<EqualizerCubit>();
    final option = await showAppBottomSheet<_PlaybackOption>(
      context: context,
      title: l10n.tr('playbackOptions'),
      builder: (sheetContext) => MultiBlocProvider(
        providers: [
          BlocProvider<PlayerBloc>.value(value: player),
          BlocProvider<EqualizerCubit>.value(value: equalizer),
        ],
        child: Builder(
          builder: (context) {
            final (speed, timer) = context.select<PlayerBloc, (double, bool)>(
              (bloc) => (bloc.state.speed, bloc.state.isSleepTimerActive),
            );
            final eq = context.select<EqualizerCubit, bool>(
              (bloc) => playerEqualizerEnabled(bloc.state),
            );
            String status(bool active) =>
                l10n.tr(active ? 'playbackOptionOn' : 'playbackOptionOff');
            final options = [
              (
                _PlaybackOption.speed,
                Icons.speed_rounded,
                'playbackSpeed',
                '${speed == speed.roundToDouble() ? speed.toInt() : speed}×',
              ),
              (
                _PlaybackOption.equalizer,
                Icons.equalizer_rounded,
                'equalizer',
                status(eq),
              ),
              (
                _PlaybackOption.timer,
                Icons.bedtime_outlined,
                'sleepTimer',
                status(timer),
              ),
              (_PlaybackOption.info, Icons.info_outline, 'trackDetails', null),
              (
                _PlaybackOption.style,
                Icons.auto_awesome_mosaic_outlined,
                'playerStyle',
                l10n.tr('playerLayoutMinimal'),
              ),
            ];
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (option, icon, key, value) in options)
                  ListTile(
                    leading: Icon(icon),
                    title: Text(l10n.tr(key)),
                    trailing: value == null ? null : Text(value),
                    enabled: option != _PlaybackOption.info || song != null,
                    onTap: option == _PlaybackOption.info && song == null
                        ? null
                        : () => Navigator.pop(sheetContext, option),
                  ),
                if (timer) const SleepTimerIndicator(),
              ],
            );
          },
        ),
      ),
    );
    if (!context.mounted || option == null) return;
    switch (option) {
      case _PlaybackOption.speed:
        showPlaybackSpeedSheet(
          context,
          currentSpeed: player.state.speed,
          speedOptions: speedOptions,
        );
      case _PlaybackOption.equalizer:
        await Navigator.of(context).pushNamed(AppRouter.equalizerRoute);
      case _PlaybackOption.timer:
        await showSleepTimerSheet(context);
      case _PlaybackOption.info:
        if (song case final track?) await showTrackInfoSheet(context, track);
      case _PlaybackOption.style:
        await showPlayerStyleSheet(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final track = song;
    final lyricsVisible = showLyrics && track != null && lyricsBuilder != null;
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (!lyricsVisible) ...[
              SizedBox.square(
                dimension: 72,
                child: PlayerArtworkStage(
                  mediaItem: mediaItem,
                  songModel: song,
                  showLyrics: false,
                  isLandscape: false,
                  style: PlayerStyle.minimal,
                ),
              ),
              const SizedBox(width: AppSpacing.smMd),
            ],
            Expanded(
              child: PlayerTrackHeader(mediaItem: mediaItem, songModel: song),
            ),
          ],
        ),
        const SeekBar(),
        const PlayerControlsRow(),
        const SizedBox(height: AppSpacing.smMd),
        Row(
          children: [
            if (track != null)
              Expanded(
                child: FavoriteDockAction(
                  mediaItemId: mediaItem.id,
                  filled: false,
                ),
              ),
            Expanded(
              child: PlayerDockAction(
                filled: false,
                icon: lyricsVisible
                    ? Icons.lyrics_rounded
                    : Icons.lyrics_outlined,
                label: l10n.tr('lyrics'),
                isActive: lyricsVisible,
                onTap: track == null ? null : onToggleLyrics,
              ),
            ),
            Expanded(
              child: PlayerDockAction(
                filled: false,
                icon: Icons.queue_music_rounded,
                label: l10n.tr('queueLabel'),
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRouter.queueRoute),
              ),
            ),
            Expanded(
              child: PlayerDockAction(
                filled: false,
                icon: Icons.more_horiz_rounded,
                label: l10n.tr('playerMore'),
                onTap: () => _showOptions(context),
              ),
            ),
          ],
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, body) {
        final content = Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: body.maxWidth < 320 ? AppSpacing.sm : AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: controls,
            ),
          ),
        );
        if (lyricsVisible) {
          return Column(
            children: [
              Expanded(child: lyricsBuilder!(context, track)),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: (body.maxHeight - 80).clamp(0, body.maxHeight),
                ),
                child: SingleChildScrollView(child: content),
              ),
            ],
          );
        }
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: body.maxHeight),
            child: Align(alignment: const Alignment(0, 0.22), child: content),
          ),
        );
      },
    );
  }
}
