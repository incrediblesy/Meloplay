import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/lyrics/presentation/player_lyrics_view.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_style_sheet.dart';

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
          onLongPress: () => showPlayerStyleSheet(context),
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
                              ? _buildVinylDisc(
                                  context,
                                  artSize,
                                  isPlaying: isPlaying,
                                  reduceMotion: reduceMotion,
                                )
                              : CachedArtwork(
                                  key: ValueKey(widget.mediaItem.id),
                                  id: int.tryParse(widget.mediaItem.id) ?? 0,
                                  type: ArtworkKind.audio,
                                  size: artSize,
                                  decodeSize: 900,
                                  borderRadius: radius,
                                ),
                        );

                        final targetRadius = playerStyle == PlayerStyle.vinyl
                            ? artSize / 2
                            : radius;

                        final artworkStack = Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            if (playerStyle != PlayerStyle.minimal)
                              _ArtworkBloomGlow(
                                songId: int.tryParse(widget.mediaItem.id) ?? 0,
                                size: artSize,
                                borderRadius: targetRadius,
                                isPlaying: isPlaying,
                                isDark: isDark,
                                reduceMotion: reduceMotion,
                              ),
                            Container(
                              width: artSize,
                              height: artSize,
                              decoration: BoxDecoration(
                                shape: playerStyle == PlayerStyle.vinyl
                                    ? BoxShape.circle
                                    : BoxShape.rectangle,
                                borderRadius: playerStyle == PlayerStyle.vinyl
                                    ? null
                                    : BorderRadius.circular(radius),
                                border: playerStyle == PlayerStyle.minimal
                                    ? Border.all(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(
                                              alpha: isDark ? 0.14 : 0.10,
                                            ),
                                        width: 1,
                                      )
                                    : null,
                                boxShadow: playerStyle == PlayerStyle.minimal
                                    ? const []
                                    : [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: isDark ? 0.36 : 0.16,
                                          ),
                                          blurRadius: 20,
                                          offset: const Offset(0, 10),
                                        ),
                                        BoxShadow(
                                          color:
                                              (widget.ambientColor ??
                                                      Colors.black)
                                                  .withValues(
                                                    alpha: isDark
                                                        ? (isPlaying
                                                              ? 0.24
                                                              : 0.10)
                                                        : 0.10,
                                                  ),
                                          blurRadius: isPlaying ? 38 : 22,
                                          spreadRadius: isPlaying ? 2 : 0,
                                        ),
                                      ],
                              ),
                              child: artChild,
                            ),
                          ],
                        );

                        return AnimatedScale(
                          scale: (isPlaying ? 1.0 : 0.92) * dragScale,
                          duration: _dragX == 0 && !reduceMotion
                              ? const Duration(milliseconds: 300)
                              : Duration.zero,
                          curve: Curves.easeOutCubic,
                          child: artworkStack,
                        );
                      },
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildVinylDisc(
    BuildContext context,
    double size, {
    required bool isPlaying,
    required bool reduceMotion,
  }) {
    final innerSize = size * 0.56;
    final spindleSize = (size * 0.085).clamp(14.0, 24.0);
    final accentColor = Theme.of(context).colorScheme.primary;

    return SizedBox(
      key: const ValueKey('vinyl_disc'),
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // Rotating vinyl record + concentric grooves + center label artwork
          RotationTransition(
            turns: _vinylController,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [
                    Color(0xFF1F1F24),
                    Color(0xFF111115),
                    Color(0xFF1A1A20),
                    Color(0xFF0A0A0D),
                  ],
                  stops: [0.0, 0.52, 0.78, 1.0],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.14),
                  width: 1.5,
                ),
              ),
              child: CustomPaint(
                painter: _VinylGroovesPainter(
                  innerFraction: innerSize / (size > 0 ? size : 1),
                ),
                child: Center(
                  child: Container(
                    width: innerSize + 6,
                    height: innerSize + 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.20),
                        width: 1.5,
                      ),
                    ),
                    padding: const EdgeInsets.all(2),
                    child: ClipOval(
                      child: AnimatedSwitcher(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        child: CachedArtwork(
                          key: ValueKey('vinyl_art_${widget.mediaItem.id}'),
                          id: int.tryParse(widget.mediaItem.id) ?? 0,
                          type: ArtworkKind.audio,
                          size: innerSize,
                          decodeSize: 900,
                          borderRadius: innerSize / 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Stationary diagonal specular sheen (stays fixed as disc spins)
          IgnorePointer(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: SweepGradient(
                  startAngle: 0,
                  endAngle: 6.283185,
                  colors: [
                    Colors.transparent,
                    Colors.white.withValues(alpha: 0.08),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.white.withValues(alpha: 0.06),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.12, 0.24, 0.50, 0.62, 0.76],
                ),
              ),
            ),
          ),
          // Center spindle hole
          IgnorePointer(
            child: Container(
              width: spindleSize,
              height: spindleSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.34),
                  width: 2,
                ),
              ),
            ),
          ),
          // Minimalist animated tonearm pivoted at top-right
          if (size >= 160)
            Positioned(
              top: -4,
              right: -6,
              child: IgnorePointer(
                child: AnimatedRotation(
                  turns: isPlaying ? 0.0 : -0.065,
                  alignment: const Alignment(0.65, -0.78),
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 360),
                  curve: Curves.easeOutCubic,
                  child: CustomPaint(
                    size: Size(size * 0.30, size * 0.48),
                    painter: _VinylTonearmPainter(accentColor: accentColor),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VinylGroovesPainter extends CustomPainter {
  const _VinylGroovesPainter({required this.innerFraction});

  final double innerFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.shortestSide / 2;
    final startR = maxR * (innerFraction + 0.05);
    final endR = maxR - 4;
    if (endR <= startR) return;

    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;

    const ringCount = 10;
    final step = (endR - startR) / ringCount;
    for (var i = 0; i < ringCount; i++) {
      final r = startR + step * i;
      groovePaint.color = Colors.white.withValues(
        alpha: i.isEven ? 0.065 : 0.032,
      );
      canvas.drawCircle(center, r, groovePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VinylGroovesPainter oldDelegate) =>
      oldDelegate.innerFraction != innerFraction;
}

class _VinylTonearmPainter extends CustomPainter {
  const _VinylTonearmPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width * 0.78, size.height * 0.12);
    final elbow = Offset(size.width * 0.62, size.height * 0.66);
    final stylus = Offset(size.width * 0.34, size.height * 0.88);

    // Subtle drop shadow
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final armPath = Path()
      ..moveTo(pivot.dx, pivot.dy)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(stylus.dx, stylus.dy);
    canvas.drawPath(armPath.shift(const Offset(0, 2)), shadowPaint);

    // Metallic arm shaft
    final armPaint = Paint()
      ..color = const Color(0xFFD6D8DF)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(armPath, armPaint);

    // Pivot base housing
    canvas.drawCircle(pivot, 10, Paint()..color = const Color(0xFF2B2D36));
    canvas.drawCircle(
      pivot,
      10,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(pivot, 4, Paint()..color = accentColor);

    // Cartridge headshell at stylus tip
    final headPaint = Paint()
      ..color = const Color(0xFF23252E)
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.lerp(elbow, stylus, 0.76)!, stylus, headPaint);
  }

  @override
  bool shouldRepaint(covariant _VinylTonearmPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

/// Multi-color blurred artwork halo behind the album art that gently breathes
/// while playing, replacing a flat single-color box shadow with an organic glow.
class _ArtworkBloomGlow extends StatefulWidget {
  const _ArtworkBloomGlow({
    required this.songId,
    required this.size,
    required this.borderRadius,
    required this.isPlaying,
    required this.isDark,
    required this.reduceMotion,
  });

  final int songId;
  final double size;
  final double borderRadius;
  final bool isPlaying;
  final bool isDark;
  final bool reduceMotion;

  @override
  State<_ArtworkBloomGlow> createState() => _ArtworkBloomGlowState();
}

class _ArtworkBloomGlowState extends State<_ArtworkBloomGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5600),
    );
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant _ArtworkBloomGlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final shouldPulse = widget.isPlaying && !widget.reduceMotion;
    if (shouldPulse && !_pulseController.isAnimating) {
      _pulseController.repeat();
    } else if (!shouldPulse && _pulseController.isAnimating) {
      _pulseController.stop();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.size <= 0) return const SizedBox.shrink();

    // The blurred halo is decorative. Skip its extra image decode and filter
    // until the sheet finishes expanding; once revealed, keep it painted while
    // the user drags the sheet closed so it never flickers during the drag.
    final tickerEnabled = TickerMode.valuesOf(context).enabled;
    if (!tickerEnabled && !_visible) {
      return const SizedBox.shrink();
    }
    if (!_visible) {
      // Fade the halo in after the sheet settles instead of popping it on at
      // full opacity on the first post-transition frame.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_visible) setState(() => _visible = true);
      });
    }

    final targetOpacity = widget.isDark
        ? (widget.isPlaying ? 0.56 : 0.24)
        : (widget.isPlaying ? 0.34 : 0.16);

    final blurredArt = RepaintBoundary(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: 28,
          sigmaY: 28,
          tileMode: TileMode.decal,
        ),
        child: CachedArtwork(
          id: widget.songId,
          type: ArtworkKind.audio,
          size: widget.size,
          decodeSize: 64,
          borderRadius: widget.borderRadius,
        ),
      ),
    );

    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: _visible ? targetOpacity : 0.0,
        duration: widget.reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 480),
        curve: Curves.easeOut,
        child: AnimatedBuilder(
          animation: _pulseController,
          child: blurredArt,
          builder: (context, child) {
            final angle = widget.reduceMotion
                ? 0.0
                : _pulseController.value * 2.0 * math.pi;
            final scale = widget.isPlaying
                ? 1.03 + math.sin(angle) * 0.035
                : 0.98;
            final dx = widget.isPlaying ? math.cos(angle) * 3.5 : 0.0;
            final dy = widget.isPlaying ? 8.0 + math.sin(angle) * 3.0 : 6.0;
            return Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.scale(scale: scale, child: child),
            );
          },
        ),
      ),
    );
  }
}
