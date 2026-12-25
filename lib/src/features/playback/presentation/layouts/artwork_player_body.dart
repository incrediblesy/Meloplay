import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_artwork_stage.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_controls_row.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_track_header.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_utility_dock.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_up_next_row.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/sleep_timer_indicator.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/app/widgets/player/seek_bar.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_lyrics_builder.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

class ArtworkPlayerBody extends StatelessWidget {
  const ArtworkPlayerBody({
    super.key,
    required this.header,
    required this.mediaItem,
    required this.songModel,
    required this.screenHeight,
    required this.showLyrics,
    required this.isLandscape,
    required this.style,
    required this.immersiveArtwork,
    required this.immersiveSurface,
    required this.onToggleLyrics,
    required this.speedOptions,
    this.lyricsBuilder,
  });

  final Widget header;
  final MediaItem mediaItem;
  final SongModel? songModel;
  final double screenHeight;
  final bool showLyrics;
  final bool isLandscape;
  final PlayerStyle style;
  final bool immersiveArtwork;
  final Color? immersiveSurface;
  final VoidCallback onToggleLyrics;
  final List<double> speedOptions;
  final PlayerLyricsBuilder? lyricsBuilder;

  @override
  Widget build(BuildContext context) {
    final artwork = PlayerArtworkStage(
      lyricsBuilder: lyricsBuilder,
      mediaItem: mediaItem,
      songModel: songModel,
      showLyrics: showLyrics,
      isLandscape: isLandscape,
      style: style,
      showCover: !immersiveArtwork,
    );
    final compact = screenHeight < 600 || isLandscape;
    final wideSquare = style == PlayerStyle.classic && !isLandscape;
    final gutter = compact ? AppSpacing.sm : AppSpacing.lg;
    final sectionGap = compact ? AppSpacing.sm : AppSpacing.smMd;
    Widget inset(Widget child) => Padding(
      padding: EdgeInsets.symmetric(horizontal: gutter),
      child: child,
    );
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: sectionGap),
        inset(PlayerTrackHeader(mediaItem: mediaItem, songModel: songModel)),
        BlocSelector<PlayerBloc, PlayerState, bool>(
          selector: (state) =>
              state.isSleepTimerActive &&
              (state.sleepAtEndOfTrack ||
                  state.effectiveSleepTimerRemaining != null),
          builder: (context, showTimer) => showTimer
              ? Column(
                  children: [
                    SizedBox(height: sectionGap),
                    inset(const SleepTimerIndicator()),
                    SizedBox(height: sectionGap),
                  ],
                )
              : SizedBox(height: sectionGap),
        ),
        PlayerUtilityDock(
          gutter: gutter,
          song: songModel,
          showLyrics: showLyrics,
          speedOptions: speedOptions,
          onToggleLyrics: onToggleLyrics,
        ),
        inset(const SeekBar()),
        inset(const PlayerControlsRow()),
        SizedBox(height: sectionGap),
        inset(const PlayerUpNextRow()),
      ],
    );
    final paddedControls = SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: EdgeInsets.only(bottom: sectionGap),
      child: controls,
    );
    if (immersiveArtwork) {
      return Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (showLyrics)
                  ColoredBox(
                    color:
                        immersiveSurface ??
                        Theme.of(context).scaffoldBackgroundColor,
                  )
                else
                  _ImmersiveArtwork(
                    id: int.tryParse(mediaItem.id) ?? 0,
                    surface:
                        immersiveSurface ??
                        Theme.of(context).scaffoldBackgroundColor,
                  ),
                Column(
                  children: [
                    header,
                    Expanded(child: artwork),
                  ],
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight:
                  (screenHeight - MediaQuery.viewPaddingOf(context).top - 152)
                      .clamp(0, screenHeight),
            ),
            child: paddedControls,
          ),
        ],
      );
    }
    return Column(
      children: [
        header,
        if (isLandscape)
          Expanded(
            child: Row(
              children: [
                Expanded(child: artwork),
                Expanded(flex: 2, child: Center(child: paddedControls)),
              ],
            ),
          )
        else
          Expanded(
            child: LayoutBuilder(
              builder: (context, body) {
                return Column(
                  children: [
                    Expanded(
                      child: wideSquare
                          ? Padding(
                              padding: EdgeInsets.symmetric(horizontal: gutter),
                              child: artwork,
                            )
                          : artwork,
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: (body.maxHeight - (compact ? 88 : 100))
                            .clamp(0, body.maxHeight),
                      ),
                      child: paddedControls,
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

/// A single, full-width cover fades into the controls' surface.
class _ImmersiveArtwork extends StatelessWidget {
  const _ImmersiveArtwork({required this.id, required this.surface});

  final int id;
  final Color surface;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Stack(
      fit: StackFit.expand,
      children: [
        AnimatedSwitcher(
          duration: AppMotion.resolve(
            context,
            const Duration(milliseconds: 150),
          ),
          child: CachedArtwork(
            key: ValueKey(id),
            id: id,
            type: ArtworkKind.audio,
            size: null,
            decodeSize: 720,
            borderRadius: 0,
          ),
        ),
        AnimatedContainer(
          duration: AppMotion.resolve(
            context,
            const Duration(milliseconds: 150),
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                AppArtworkColors.scrim(0.68),
                AppArtworkColors.scrim(0.05),
                surface.withValues(alpha: 0.55),
                surface,
              ],
              stops: const [0, 0.32, 0.72, 1],
            ),
          ),
        ),
      ],
    ),
  );
}
