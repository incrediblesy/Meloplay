import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_lyrics_view.dart';

/// Main center stage of [PlayerPage]: switches smoothly between the interactive
/// swipe-to-skip album artwork and the immersive synced [PlayerLyricsView].
class PlayerArtworkStage extends StatefulWidget {
  const PlayerArtworkStage({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.showLyrics,
    required this.isLandscape,
    required this.ambientColor,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool showLyrics;
  final bool isLandscape;
  final Color? ambientColor;

  @override
  State<PlayerArtworkStage> createState() => _PlayerArtworkStageState();
}

class _PlayerArtworkStageState extends State<PlayerArtworkStage>
    with SingleTickerProviderStateMixin {
  double _dragX = 0;
  bool _crossedSkipThreshold = false;
  late final AnimationController _vinylController;

  @override
  void initState() {
    super.initState();
    _vinylController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
  }

  @override
  void dispose() {
    _vinylController.dispose();
    super.dispose();
  }

  void _syncVinylSpin({required bool shouldSpin}) {
    if (shouldSpin) {
      if (!_vinylController.isAnimating) {
        _vinylController.repeat();
      }
    } else if (_vinylController.isAnimating) {
      _vinylController.stop();
    }
  }

  @override
  void didUpdateWidget(covariant PlayerArtworkStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaItem.id != widget.mediaItem.id && _dragX != 0) {
      _dragX = 0;
      _crossedSkipThreshold = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final showingLyrics = widget.showLyrics && widget.songModel != null;
    var playerStyle = PlayerStyle.classic;
    try {
      playerStyle = context.select<ThemeBloc, PlayerStyle>(
        (bloc) => bloc.state.playerStyle,
      );
    } catch (_) {
      playerStyle = PlayerStyle.classic;
    }

    if (showingLyrics || playerStyle != PlayerStyle.vinyl) {
      _syncVinylSpin(shouldSpin: false);
    }

    final horizontalPad = widget.isLandscape
        ? 0.0
        : (playerStyle == PlayerStyle.immersive ? 10.0 : 28.0);

    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: showingLyrics
          ? PlayerLyricsView(
              key: const ValueKey('player_lyrics_stage'),
              song: widget.songModel!,
            )
          : Padding(
              key: const ValueKey('player_artwork_stage'),
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: widget.isLandscape ? 0 : 12,
              ),
              child: Center(child: _buildArtwork(context, playerStyle)),
            ),
    );
  }

  Widget _buildArtwork(BuildContext context, PlayerStyle playerStyle) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxArt = switch (playerStyle) {
          PlayerStyle.immersive => 380.0,
          PlayerStyle.minimal => 250.0,
          _ => 340.0,
        };
        final artSize = constraints.biggest.shortestSide.clamp(0.0, maxArt);
        final radius = switch (playerStyle) {
          PlayerStyle.immersive => 24.0,
          PlayerStyle.minimal => 16.0,
          _ => 20.0,
        };
        final dragFraction = (_dragX.abs() / 140.0).clamp(0.0, 1.0);
        final dragScale = 1.0 - (dragFraction * 0.06);
        final dragOpacity = 1.0 - (dragFraction * 0.28);

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: (details) {
            final next = (_dragX + details.delta.dx).clamp(-140.0, 140.0);
            final crossed = next.abs() >= 72;
            if (crossed && !_crossedSkipThreshold) {
              HapticFeedback.selectionClick();
            }
            _crossedSkipThreshold = crossed;
            setState(() {
              _dragX = next;
            });
          },
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            final dx = _dragX;
            _crossedSkipThreshold = false;
            setState(() => _dragX = 0);
            if (v < -240 || dx <= -72) {
              HapticFeedback.selectionClick();
              context.read<PlayerBloc>().add(PlayerNext());
            } else if (v > 240 || dx >= 72) {
              HapticFeedback.selectionClick();
              context.read<PlayerBloc>().add(
                const PlayerPrevious(forceSkip: true),
              );
            }
          },
          onHorizontalDragCancel: () {
            _crossedSkipThreshold = false;
            if (_dragX != 0) setState(() => _dragX = 0);
          },
          child: playerStyle == PlayerStyle.immersive && !widget.isLandscape
              ? const SizedBox.expand()
              : AnimatedContainer(
                  duration: _dragX == 0 && !reduceMotion
                      ? const Duration(milliseconds: 220)
                      : Duration.zero,
                  curve: Curves.easeOutCubic,
                  transform: Matrix4.translationValues(_dragX * 0.55, 0, 0),
                  child: AnimatedOpacity(
                    duration: _dragX == 0 && !reduceMotion
                        ? const Duration(milliseconds: 200)
                        : Duration.zero,
                    opacity: dragOpacity,
                    child: BlocSelector<PlayerBloc, PlayerState, bool>(
                      selector: (state) => state.isPlaying,
                      builder: (context, isPlaying) {
                        if (playerStyle == PlayerStyle.vinyl) {
                          _syncVinylSpin(
                            shouldSpin: isPlaying && !reduceMotion,
                          );
                        }
                        final artChild = AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          child: playerStyle == PlayerStyle.vinyl
                              ? _buildVinylDisc(context, artSize)
                              : CachedArtwork(
                                  key: ValueKey(widget.mediaItem.id),
                                  id: int.tryParse(widget.mediaItem.id) ?? 0,
                                  type: ArtworkKind.audio,
                                  size: artSize,
                                  decodeSize: 900,
                                  borderRadius: radius,
                                ),
                        );

                        return AnimatedScale(
                          scale: (isPlaying ? 1.0 : 0.92) * dragScale,
                          duration: _dragX == 0 && !reduceMotion
                              ? const Duration(milliseconds: 300)
                              : Duration.zero,
                          curve: Curves.easeOutCubic,
                          child: Container(
                            width: artSize,
                            height: artSize,
                            decoration: BoxDecoration(
                              shape: playerStyle == PlayerStyle.vinyl
                                  ? BoxShape.circle
                                  : BoxShape.rectangle,
                              borderRadius: playerStyle == PlayerStyle.vinyl
                                  ? null
                                  : BorderRadius.circular(radius),
                              boxShadow: playerStyle == PlayerStyle.minimal
                                  ? const []
                                  : [
                                      BoxShadow(
                                        color:
                                            (widget.ambientColor ??
                                                    Colors.black)
                                                .withValues(
                                                  alpha: isDark
                                                      ? (isPlaying
                                                            ? 0.42
                                                            : 0.24)
                                                      : 0.18,
                                                ),
                                        blurRadius: isPlaying ? 30 : 18,
                                        offset: const Offset(0, 12),
                                      ),
                                    ],
                            ),
                            child: artChild,
                          ),
                        );
                      },
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildVinylDisc(BuildContext context, double size) {
    final innerSize = size * 0.62;
    final spindleSize = (size * 0.09).clamp(14.0, 26.0);
    return RotationTransition(
      key: ValueKey('vinyl_${widget.mediaItem.id}'),
      turns: _vinylController,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            colors: [
              Color(0xFF26262C),
              Color(0xFF141418),
              Color(0xFF202026),
              Color(0xFF0E0E11),
            ],
            stops: [0.0, 0.52, 0.78, 1.0],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.12),
            width: 1.5,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipOval(
              child: CachedArtwork(
                id: int.tryParse(widget.mediaItem.id) ?? 0,
                type: ArtworkKind.audio,
                size: innerSize,
                decodeSize: 700,
                borderRadius: innerSize / 2,
              ),
            ),
            Container(
              width: spindleSize,
              height: spindleSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.28),
                  width: 2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
