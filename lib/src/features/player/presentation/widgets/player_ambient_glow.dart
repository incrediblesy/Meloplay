import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Animated dual-radial ambient glow backdrop behind the Now Playing screen.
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
      duration: const Duration(seconds: 6),
    );
    if (widget.isPlaying) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant PlayerAmbientGlowBackdrop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPlaying && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isPlaying && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondary = Theme.of(context).colorScheme.secondary;
    final primaryAlpha = isDark ? 0.42 : 0.22;
    final secondaryAlpha = isDark ? 0.30 : 0.16;

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedOpacity(
          opacity: widget.isPlaying ? 1.0 : 0.25,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOut,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final wave = math.sin(t * math.pi);
              return DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.7 + t * 1.4, -0.62 + wave * 0.32),
                    radius: 0.95 + wave * 0.18,
                    stops: const [0.0, 0.45, 1.0],
                    colors: [
                      widget.glowColor.withValues(alpha: primaryAlpha),
                      widget.glowColor.withValues(alpha: primaryAlpha * 0.4),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0.7 - t * 1.4, 0.32 - wave * 0.30),
                      radius: 0.9 + (1 - wave) * 0.18,
                      stops: const [0.0, 0.45, 1.0],
                      colors: [
                        secondary.withValues(alpha: secondaryAlpha),
                        secondary.withValues(alpha: secondaryAlpha * 0.4),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
