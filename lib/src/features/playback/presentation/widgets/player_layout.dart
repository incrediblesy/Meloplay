import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_artwork_stage.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_controls_row.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_top_header.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_track_header.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_utility_dock.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/sleep_timer_indicator.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/shared/presentation/player/seek_bar.dart';

class PlayerLayout extends StatelessWidget {
  const PlayerLayout({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.screenHeight,
    required this.showLyrics,
    required this.isLandscape,
    required this.onToggleLyrics,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
    this.style = PlayerStyle.classic,
    this.immersiveArtwork = false,
    this.immersiveSurface,
    this.overArtwork = false,
  });

  static const _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  final MediaItem mediaItem;
  final SongModel? songModel;
  final double screenHeight;
  final bool showLyrics;
  final bool isLandscape;
  final PlayerStyle style;
  final bool immersiveArtwork;
  final Color? immersiveSurface;
  final bool overArtwork;
  final VoidCallback onToggleLyrics;
  final GestureDragStartCallback onDragStart;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;
  final GestureDragCancelCallback onDragCancel;

  @override
  Widget build(BuildContext context) {
    final header = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: onDragStart,
      onVerticalDragUpdate: onDragUpdate,
      onVerticalDragEnd: onDragEnd,
      onVerticalDragCancel: onDragCancel,
      child: Padding(
        padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
        child: PlayerTopHeader(
          mediaItem: mediaItem,
          songModel: songModel,
          compact: isLandscape,
          overArtwork: overArtwork,
        ),
      ),
    );
    final artwork = PlayerArtworkStage(
      mediaItem: mediaItem,
      songModel: songModel,
      showLyrics: showLyrics,
      isLandscape: isLandscape,
      style: style,
      showCover: !immersiveArtwork,
    );
    final dismissibleArtwork = showLyrics || isLandscape
        ? artwork
        : GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragStart: onDragStart,
            onVerticalDragUpdate: onDragUpdate,
            onVerticalDragEnd: onDragEnd,
            onVerticalDragCancel: onDragCancel,
            child: artwork,
          );
    final metadata = Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: PlayerTrackHeader(mediaItem: mediaItem, songModel: songModel),
    );
    final groupArtworkAndMetadata =
        !isLandscape && !immersiveArtwork && screenHeight >= 500;
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!groupArtworkAndMetadata) metadata,
        const SizedBox(height: AppSpacing.md),
        const SleepTimerIndicator(),
        PlayerUtilityDock(
          showLyrics: showLyrics,
          speedOptions: _speedOptions,
          onToggleLyrics: onToggleLyrics,
        ),
        const SizedBox(height: AppSpacing.smMd),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Column(children: [SeekBar(), PlayerControlsRow()]),
        ),
      ],
    );
    final paddedControls = SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: EdgeInsets.only(
        bottom: isLandscape ? AppSpacing.md : AppSpacing.lg,
      ),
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
                    Expanded(child: dismissibleArtwork),
                  ],
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: screenHeight * 0.65),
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
                Expanded(child: dismissibleArtwork),
                Expanded(flex: 2, child: Center(child: paddedControls)),
              ],
            ),
          )
        else ...[
          if (groupArtworkAndMetadata)
            Expanded(
              child: Column(
                children: [
                  Flexible(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: math.min(
                          MediaQuery.sizeOf(context).width +
                              (style == PlayerStyle.immersive ? 4 : -32),
                          switch (style) {
                            PlayerStyle.minimal => 274.0,
                            PlayerStyle.immersive => 404.0,
                            _ => 364.0,
                          },
                        ),
                      ),
                      child: SizedBox.expand(child: dismissibleArtwork),
                    ),
                  ),
                  metadata,
                ],
              ),
            )
          else
            Expanded(child: dismissibleArtwork),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: screenHeight * 0.65),
            child: paddedControls,
          ),
        ],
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
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 150),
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
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.68),
                Colors.black.withValues(alpha: 0.05),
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
