import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Lightweight 3-bar animated equalizer indicator for the active playing track.
/// Automatically pauses its [AnimationController] when [isPlaying] is false.
class AnimatedEqBars extends StatefulWidget {
  const AnimatedEqBars({
    super.key,
    required this.isPlaying,
    required this.color,
    this.size = 20,
  });

  final bool isPlaying;
  final Color color;
  final double size;

  @override
  State<AnimatedEqBars> createState() => _AnimatedEqBarsState();
}

class _AnimatedEqBarsState extends State<AnimatedEqBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    _syncAnimation();
  }

  void _syncAnimation() {
    final shouldAnimate = widget.isPlaying && !_reducedMotion;
    if (shouldAnimate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!shouldAnimate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void didUpdateWidget(AnimatedEqBars oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value * 2 * math.pi;
          final barWidth = widget.size * 0.2;
          final maxHeight = widget.size;

          double heightFor(double phase) {
            if (!widget.isPlaying || _reducedMotion) return maxHeight * 0.28;
            final wave = (math.sin(t + phase) + 1) / 2;
            return maxHeight * (0.25 + 0.75 * wave);
          }

          return SizedBox(
            width: widget.size,
            height: widget.size,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _bar(barWidth, heightFor(0.0)),
                _bar(barWidth, heightFor(2.1)),
                _bar(barWidth, heightFor(4.2)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _bar(double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: BorderRadius.circular(width),
      ),
    );
  }
}
