import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Displays [text] on a single line and smoothly scrolls it horizontally
/// only when it overflows the available width.
///
/// When the text fits within [LayoutBuilder] constraints, no ticker or scroll
/// controller is allocated, keeping idle cost at zero.
class MarqueeText extends StatefulWidget {
  const MarqueeText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.velocity = 32.0,
    this.pauseDuration = const Duration(milliseconds: 1400),
    this.gap = 48.0,
  });

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final double velocity;
  final Duration pauseDuration;
  final double gap;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> {
  ScrollController? _scrollController;
  final ValueNotifier<bool> _hasLeftFade = ValueNotifier<bool>(false);
  Timer? _pauseTimer;
  bool _isAnimating = false;
  double _overflowDistance = 0;

  String? _measuredText;
  TextStyle? _measuredStyle;
  TextScaler? _measuredScaler;
  TextDirection? _measuredDirection;
  double _measuredWidth = 0;

  @override
  void didUpdateWidget(covariant MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _measuredText = null;
      _stopAndReset();
    }
  }

  @override
  void dispose() {
    _isAnimating = false;
    _pauseTimer?.cancel();
    _scrollController?.removeListener(_onScrollChanged);
    _scrollController?.dispose();
    _hasLeftFade.dispose();
    super.dispose();
  }

  void _onScrollChanged() {
    final controller = _scrollController;
    if (controller == null || !controller.hasClients) return;
    final showFade = controller.offset > 0.5;
    if (showFade != _hasLeftFade.value) {
      _hasLeftFade.value = showFade;
    }
  }

  double _measureTextWidth(
    String text,
    TextStyle style,
    TextDirection direction,
    TextScaler scaler,
  ) {
    if (_measuredText == text &&
        _measuredStyle == style &&
        _measuredDirection == direction &&
        _measuredScaler == scaler) {
      return _measuredWidth;
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: direction,
      textScaler: scaler,
    )..layout();
    final width = painter.width;
    painter.dispose();

    _measuredText = text;
    _measuredStyle = style;
    _measuredDirection = direction;
    _measuredScaler = scaler;
    _measuredWidth = width;
    return width;
  }

  void _stopAndReset() {
    _isAnimating = false;
    _pauseTimer?.cancel();
    final needsScrollReset =
        _scrollController != null &&
        _scrollController!.hasClients &&
        _scrollController!.offset != 0;
    if (!needsScrollReset && !_hasLeftFade.value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isAnimating) return;
      if (_scrollController != null &&
          _scrollController!.hasClients &&
          _scrollController!.offset != 0) {
        _scrollController!.jumpTo(0);
      }
      if (_hasLeftFade.value) {
        _hasLeftFade.value = false;
      }
    });
  }

  void _ensureLoopStarted(double overflow) {
    _overflowDistance = overflow;
    if (_isAnimating || overflow <= 0) return;
    _scrollController ??= ScrollController()..addListener(_onScrollChanged);
    _isAnimating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scheduleStep());
  }

  void _scheduleStep() {
    if (!mounted || !_isAnimating || _overflowDistance <= 0) return;
    _pauseTimer?.cancel();
    _pauseTimer = Timer(widget.pauseDuration, _scrollToEnd);
  }

  Future<void> _scrollToEnd() async {
    if (!mounted ||
        !_isAnimating ||
        !(_scrollController?.hasClients ?? false)) {
      return;
    }
    final maxScroll = _scrollController!.position.maxScrollExtent;
    if (maxScroll <= 0) return;

    final durationMs = ((maxScroll / widget.velocity) * 1000).round().clamp(
      600,
      25000,
    );
    await _scrollController!.animateTo(
      maxScroll,
      duration: Duration(milliseconds: durationMs),
      curve: Curves.linear,
    );
    if (!mounted || !_isAnimating) return;

    _pauseTimer?.cancel();
    _pauseTimer = Timer(widget.pauseDuration, () {
      if (!mounted ||
          !_isAnimating ||
          !(_scrollController?.hasClients ?? false)) {
        return;
      }
      _scrollController!.jumpTo(0);
      _scheduleStep();
    });
  }

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(context).style
        .merge(widget.style);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedWidth || constraints.maxWidth <= 0) {
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: widget.textAlign,
            style: effectiveStyle,
          );
        }

        final textWidth = _measureTextWidth(
          widget.text,
          effectiveStyle,
          Directionality.of(context),
          MediaQuery.textScalerOf(context),
        );

        final overflows = textWidth > constraints.maxWidth;
        if (!overflows) {
          _stopAndReset();
          return Text(
            widget.text,
            maxLines: 1,
            textAlign: widget.textAlign,
            style: effectiveStyle,
          );
        }

        _ensureLoopStarted(textWidth - constraints.maxWidth);

        final scrollChild = SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.text,
                maxLines: 1,
                softWrap: false,
                style: effectiveStyle,
              ),
              SizedBox(width: widget.gap),
            ],
          ),
        );

        return RepaintBoundary(
          child: ValueListenableBuilder<bool>(
            valueListenable: _hasLeftFade,
            child: scrollChild,
            builder: (context, showLeftFade, child) {
              return ShaderMask(
                shaderCallback: (bounds) => LinearGradient(
                  colors: [
                    showLeftFade ? Colors.transparent : Colors.black,
                    Colors.black,
                    Colors.black,
                    Colors.transparent,
                  ],
                  stops: showLeftFade
                      ? const [0.0, 0.04, 0.92, 1.0]
                      : const [0.0, 0.0, 0.92, 1.0],
                ).createShader(bounds),
                blendMode: BlendMode.dstIn,
                child: child,
              );
            },
          ),
        );
      },
    );
  }
}
