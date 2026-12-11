import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/player_sheet_controller.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/presentation/player/seek_bar.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_artwork_stage.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_controls_row.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_top_header.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_track_header.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_up_next_pill.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_utility_dock.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/sleep_timer_indicator.dart';

class PlayerLayout extends StatelessWidget {
  const PlayerLayout({
    required this.mediaItem,
    required this.songModel,
    required this.screenHeight,
    required this.ambientColor,
    required this.showLyrics,
    required this.isLandscape,
    required this.onToggleLyrics,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onDragCancel,
    this.overArtwork = false,
    this.minimal = false,
    super.key,
  });

  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  final MediaItem mediaItem;
  final SongModel? songModel;
  final double screenHeight;
  final Color? ambientColor;
  final bool showLyrics;
  final bool isLandscape;
  final bool overArtwork;
  final bool minimal;
  final VoidCallback onToggleLyrics;
  final GestureDragStartCallback onDragStart;
  final GestureDragUpdateCallback onDragUpdate;
  final GestureDragEndCallback onDragEnd;
  final GestureDragCancelCallback onDragCancel;

  @override
  Widget build(BuildContext context) => isLandscape
      ? _buildLandscapeLayout(context)
      : _buildPortraitLayout(context);

  Widget _buildPortraitLayout(BuildContext context) {
    return Column(
      children: [
        _StaggeredSheetChrome(
          revealStart: 0.05,
          slideOffsetY: -10,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onVerticalDragStart: onDragStart,
            onVerticalDragUpdate: onDragUpdate,
            onVerticalDragEnd: onDragEnd,
            onVerticalDragCancel: onDragCancel,
            child: PlayerTopHeader(
              mediaItem: mediaItem,
              songModel: songModel,
              showLyrics: showLyrics,
              overArtwork: overArtwork,
            ),
          ),
        ),
        Expanded(
          child: PlayerArtworkStage(
            mediaItem: mediaItem,
            songModel: songModel,
            showLyrics: showLyrics,
            isLandscape: false,
            ambientColor: ambientColor,
          ),
        ),
        Flexible(
          flex: 0,
          child: _StaggeredSheetChrome(
            revealStart: 0.08,
            slideOffsetY: 18,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: screenHeight * 0.62),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  14,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSize(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: showLyrics
                          ? const SizedBox.shrink()
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                PlayerTrackHeader(
                                  mediaItem: mediaItem,
                                  songModel: songModel,
                                ),
                                const SizedBox(height: AppSpacing.smMd),
                              ],
                            ),
                    ),
                    const SeekBar(),
                    const SizedBox(height: 14),
                    const PlayerControlsRow(),
                    const SleepTimerIndicator(),
                    const SizedBox(height: 14),
                    PlayerUtilityDock(
                      mediaItem: mediaItem,
                      songModel: songModel,
                      showLyrics: showLyrics,
                      speedOptions: _speedOptions,
                      onToggleLyrics: onToggleLyrics,
                      minimal: minimal,
                    ),
                    const PlayerUpNextPill(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeLayout(BuildContext context) {
    return Column(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragStart: onDragStart,
          onVerticalDragUpdate: onDragUpdate,
          onVerticalDragEnd: onDragEnd,
          onVerticalDragCancel: onDragCancel,
          child: PlayerTopHeader(
            mediaItem: mediaItem,
            songModel: songModel,
            showLyrics: showLyrics,
            compact: true,
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.smMd,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: showLyrics ? 3 : 2,
                  child: PlayerArtworkStage(
                    mediaItem: mediaItem,
                    songModel: songModel,
                    showLyrics: showLyrics,
                    isLandscape: true,
                    ambientColor: ambientColor,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  flex: 3,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlayerTrackHeader(
                            mediaItem: mediaItem,
                            songModel: songModel,
                          ),
                          const SizedBox(height: 10),
                          const SeekBar(),
                          const SizedBox(height: 10),
                          const PlayerControlsRow(),
                          const SleepTimerIndicator(),
                          const SizedBox(height: 10),
                          PlayerUtilityDock(
                            mediaItem: mediaItem,
                            songModel: songModel,
                            showLyrics: showLyrics,
                            speedOptions: _speedOptions,
                            onToggleLyrics: onToggleLyrics,
                            minimal: minimal,
                          ),
                          const PlayerUpNextPill(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Staggers the reveal of [PlayerPage] chrome during the expandable sheet
/// transition so the morphing artwork leads and controls glide smoothly in.
class _StaggeredSheetChrome extends StatelessWidget {
  const _StaggeredSheetChrome({
    required this.revealStart,
    required this.slideOffsetY,
    required this.child,
  });

  final double revealStart;
  final double slideOffsetY;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final controller = PlayerSheetScope.maybeOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (controller == null || reduceMotion) return child;

    return ValueListenableBuilder<double>(
      valueListenable: controller.progress,
      child: child,
      builder: (_, progress, content) {
        final span = (1.0 - revealStart).clamp(0.05, 1.0);
        final localT = ((progress - revealStart) / span).clamp(0.0, 1.0);
        final curved = Curves.easeOutCubic.transform(localT);
        return Opacity(
          opacity: curved,
          child: Transform.translate(
            offset: Offset(0, slideOffsetY * (1.0 - curved)),
            child: content,
          ),
        );
      },
    );
  }
}
