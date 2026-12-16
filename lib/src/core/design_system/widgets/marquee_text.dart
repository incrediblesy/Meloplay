import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Scrolls one line at a steady speed when it exceeds the available width.
class MarqueeText extends StatelessWidget {
  const MarqueeText(
    this.text, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.velocity = 38,
    this.pauseDuration = const Duration(milliseconds: 900),
  }) : assert(velocity > 0);

  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final double velocity;
  final Duration pauseDuration;

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final line = Text(
      text,
      style: effectiveStyle,
      textAlign: textAlign,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );
    final enabled =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
    if (!enabled) return line;

    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedWidth || constraints.maxWidth <= 0) {
          return line;
        }
        final painter = TextPainter(
          text: TextSpan(text: text, style: effectiveStyle),
          maxLines: 1,
          textDirection: direction,
          textScaler: scaler,
          locale: Localizations.maybeLocaleOf(context),
        )..layout();
        final extent = painter.width - constraints.maxWidth;
        painter.dispose();
        if (extent <= 0) return line;

        return _ScrollingLine(
          key: ValueKey((
            text,
            effectiveStyle,
            scaler,
            direction,
            extent,
            velocity,
            pauseDuration,
          )),
          extent: extent,
          velocity: velocity,
          pause: pauseDuration,
          child: line,
        );
      },
    );
  }
}

class _ScrollingLine extends StatefulWidget {
  const _ScrollingLine({
    super.key,
    required this.extent,
    required this.velocity,
    required this.pause,
    required this.child,
  });

  final double extent;
  final double velocity;
  final Duration pause;
  final Widget child;

  @override
  State<_ScrollingLine> createState() => _ScrollingLineState();
}

class _ScrollingLineState extends State<_ScrollingLine> {
  final _controller = ScrollController(keepScrollOffset: false);
  Timer? _timer;
  ScrollableState? _scrollable;
  ScrollPosition? _viewport;
  bool _visible = false;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrollable = Scrollable.maybeOf(context);
    final viewport = _scrollable?.position;
    if (_viewport != viewport) {
      _viewport?.removeListener(_checkVisibility);
      _viewport = viewport;
      _viewport?.addListener(_checkVisibility);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _checkVisibility();
    });
  }

  void _checkVisibility() {
    final box = context.findRenderObject();
    final viewport = _scrollable?.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final visible =
        viewport is! RenderBox ||
        !viewport.hasSize ||
        (box.localToGlobal(Offset.zero) & box.size).overlaps(
          viewport.localToGlobal(Offset.zero) & viewport.size,
        );
    if (visible == _visible) return;
    _visible = visible;
    final generation = ++_generation;
    _timer?.cancel();
    if (visible) {
      _schedule(generation);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && generation == _generation && _controller.hasClients) {
          _controller.jumpTo(0);
        }
      });
    }
  }

  void _schedule(int generation) {
    _timer = Timer(widget.pause, () => unawaited(_scroll(generation)));
  }

  Future<void> _scroll(int generation) async {
    if (!mounted || generation != _generation || !_controller.hasClients) {
      return;
    }
    await _controller.animateTo(
      _controller.position.maxScrollExtent,
      duration: Duration(
        milliseconds: (1000 * widget.extent / widget.velocity).ceil(),
      ),
      curve: Curves.linear,
    );
    if (!mounted || generation != _generation) return;
    _timer = Timer(widget.pause, () {
      if (!_controller.hasClients || generation != _generation) return;
      _controller.jumpTo(0);
      _schedule(generation);
    });
  }

  @override
  void dispose() {
    _viewport?.removeListener(_checkVisibility);
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _controller,
    scrollDirection: Axis.horizontal,
    physics: const NeverScrollableScrollPhysics(),
    child: widget.child,
  );
}
