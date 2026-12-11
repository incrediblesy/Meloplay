import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Animated multi-orb ambient glow backdrop behind the Now Playing screen.
class PlayerAmbientGlowBackdrop extends StatefulWidget {
  const PlayerAmbientGlowBackdrop({
    super.key,
    required this.isPlaying,
    required this.glowColor,
  });

  final bool isPlaying;
  final Color glowColor;

  @override
  State<PlayerAmbientGlowBackdrop> createState() =>
      _PlayerAmbientGlowBackdropState();
}

class _PlayerAmbientGlowBackdropState extends State<PlayerAmbientGlowBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
    if (widget.isPlaying) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PlayerAmbientGlowBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _shiftHue(Color base, double degrees, {double saturationBoost = 0.0}) {
    final hsl = HSLColor.fromColor(base);
    final nextHue = (hsl.hue + degrees) % 360.0;
    final nextSat = (hsl.saturation + saturationBoost).clamp(0.0, 1.0);
    return hsl
        .withHue(nextHue < 0 ? nextHue + 360.0 : nextHue)
        .withSaturation(nextSat)
        .toColor();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion && _controller.isAnimating) {
      _controller.stop();
    } else if (!reduceMotion && widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat();
    }

    final secondaryScheme = Theme.of(context).colorScheme.secondary;
    final primaryAlpha = isDark ? 0.44 : 0.24;
    final secondaryAlpha = isDark ? 0.34 : 0.18;
    final tertiaryAlpha = isDark ? 0.26 : 0.14;

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedOpacity(
          opacity: widget.isPlaying ? 1.0 : 0.32,
          duration: const Duration(milliseconds: 520),
          curve: Curves.easeOut,
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: widget.glowColor),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, animatedColor, _) {
              final primary = animatedColor ?? widget.glowColor;
              final warmAccent = Color.lerp(
                _shiftHue(primary, 28, saturationBoost: 0.06),
                secondaryScheme,
                0.35,
              )!;
              final coolAccent = _shiftHue(primary, -26, saturationBoost: 0.04);

              return AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final angle = reduceMotion
                      ? 0.0
                      : _controller.value * 2.0 * math.pi;
                  final sinA = math.sin(angle);
                  final cosA = math.cos(angle);
                  final sin2A = math.sin(angle * 2.0);
                  final cos2A = math.cos(angle * 2.0);

                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment(
                          -0.42 + cosA * 0.46,
                          -0.54 + sinA * 0.28,
                        ),
                        radius: 1.15 + sinA * 0.16,
                        stops: const [0.0, 0.28, 0.62, 1.0],
                        colors: [
                          primary.withValues(alpha: primaryAlpha),
                          primary.withValues(alpha: primaryAlpha * 0.58),
                          primary.withValues(alpha: primaryAlpha * 0.16),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(
                            0.48 - cosA * 0.44,
                            0.24 + cosA * 0.24,
                          ),
                          radius: 1.08 + cosA * 0.14,
                          stops: const [0.0, 0.30, 0.65, 1.0],
                          colors: [
                            warmAccent.withValues(alpha: secondaryAlpha),
                            warmAccent.withValues(alpha: secondaryAlpha * 0.52),
                            warmAccent.withValues(alpha: secondaryAlpha * 0.14),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            center: Alignment(
                              sin2A * 0.52,
                              -0.08 + cos2A * 0.28,
                            ),
                            radius: 1.02 + sin2A * 0.12,
                            stops: const [0.0, 0.26, 0.60, 1.0],
                            colors: [
                              coolAccent.withValues(alpha: tertiaryAlpha),
                              coolAccent.withValues(
                                alpha: tertiaryAlpha * 0.45,
                              ),
                              coolAccent.withValues(
                                alpha: tertiaryAlpha * 0.10,
                              ),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
