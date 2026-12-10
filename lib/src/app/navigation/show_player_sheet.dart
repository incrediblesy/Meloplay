import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/features/playback/presentation/player_page.dart';

Duration _glideDuration({
  required double remainingFraction,
  required int baseMs,
  double velocityPxPerSec = 0,
}) {
  final speedBoost = (velocityPxPerSec.abs() / 1800.0).clamp(0.0, 0.52);
  final ms = (baseMs * remainingFraction * (1.0 - speedBoost)).round();
  return Duration(milliseconds: ms.clamp(95, baseMs));
}

/// Shared container-transform frame used by both [PlayerSheetRoute] and
/// [InteractivePlayerSheetDrag] so [PlayerPage] smoothly expands directly out
/// of the mini-player bar's screen rectangle (and collapses right back into it)
/// with zero `RenderFlex` relayout overhead and zero handoff flicker.
Widget buildPlayerSheetFrame({
  required BuildContext context,
  required double progress,
  required Widget child,
  Rect? sourceRect,
}) {
  final size = MediaQuery.sizeOf(context);
  final fullRect = Offset.zero & size;
  final fallbackOrigin = Rect.fromLTWH(
    8,
    (size.height - 126).clamp(0.0, size.height),
    (size.width - 16).clamp(0.0, size.width),
    62,
  );
  final origin = sourceRect ?? fallbackOrigin;

  final v = progress.clamp(0.0, 1.0);
  final currentRect = Rect.lerp(origin, fullRect, v) ?? fullRect;
  final cornerRadius = lerpDouble(16.0, 0.0, v) ?? 0.0;
  final scrimAlpha = v * 0.48;
  final contentScale = lerpDouble(0.96, 1.0, v) ?? 1.0;
  final shadowStrength = v <= 0.01 || v >= 0.99
      ? 0.0
      : (v < 0.14 ? v / 0.14 : (1.0 - v) / 0.86).clamp(0.0, 1.0);

  Widget sheet = ClipRRect(
    borderRadius: BorderRadius.circular(cornerRadius),
    child: OverflowBox(
      alignment: Alignment.topCenter,
      minWidth: size.width,
      maxWidth: size.width,
      minHeight: size.height,
      maxHeight: size.height,
      child: Transform.scale(
        scale: contentScale,
        alignment: Alignment.topCenter,
        child: child,
      ),
    ),
  );

  if (shadowStrength > 0.01) {
    sheet = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(cornerRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.34 * shadowStrength),
            blurRadius: 28 * shadowStrength,
            spreadRadius: 2 * shadowStrength,
            offset: Offset(0, 8 * shadowStrength),
          ),
        ],
      ),
      child: sheet,
    );
  }

  // Smoothly cross-fade out of the mini-player bar over the first 14% of the
  // gesture so no opaque black box ever covers the bar on start/close, while
  // avoiding any Opacity saveLayer for the remaining 86% of the animation.
  if (v < 0.14) {
    sheet = Opacity(opacity: (v / 0.14).clamp(0.0, 1.0), child: sheet);
  }

  return Stack(
    fit: StackFit.expand,
    children: [
      IgnorePointer(
        child: ColoredBox(color: Colors.black.withValues(alpha: scrimAlpha)),
      ),
      Positioned.fromRect(rect: currentRect, child: sheet),
    ],
  );
}

/// Custom GPU-composited modal route for [PlayerPage] that expands directly out
/// of [sourceRect] (the mini-player bar), supports 1:1 finger-linked swipe-down
/// collapse back into [sourceRect], and hands off seamlessly from
/// [InteractivePlayerSheetDrag].
class PlayerSheetRoute extends PageRoute<void> {
  PlayerSheetRoute({
    this.initialProgress = 0.0,
    this.initialVelocity = 0.0,
    this.sourceRect,
  });

  /// Starting animation progress (`0.0` for tap-to-open, or the exact drag
  /// fraction when handed off from [InteractivePlayerSheetDrag]).
  final double initialProgress;

  /// Vertical fling velocity (px/s) when handed off from an interactive drag.
  final double initialVelocity;

  /// Screen-space rectangle of the mini-player bar to expand from / collapse into.
  final Rect? sourceRect;

  bool _isUserDragging = false;
  double _dismissVelocity = 0.0;

  static PlayerSheetRoute? of(BuildContext context) {
    final route = ModalRoute.of(context);
    return route is PlayerSheetRoute ? route : null;
  }

  @override
  bool get opaque => false;

  @override
  bool get barrierDismissible => false;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  bool get maintainState => true;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 320);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  @override
  TickerFuture didPush() {
    final future = super.didPush();
    final c = controller;
    if (c != null) {
      final start = initialProgress.clamp(0.0, 1.0);
      final remaining = (1.0 - start).clamp(0.0, 1.0);
      c.stop();
      c.value = start;
      unawaited(
        c.animateTo(
          1.0,
          duration: _glideDuration(
            remainingFraction: remaining,
            baseMs: transitionDuration.inMilliseconds,
            velocityPxPerSec: initialVelocity,
          ),
          curve: Curves.easeOutCubic,
        ),
      );
    }
    return future;
  }

  @override
  bool didPop(void result) {
    final popped = super.didPop(result);
    final c = controller;
    if (popped && c != null && c.value > 0.0) {
      final remainingFraction = c.value.clamp(0.0, 1.0);
      unawaited(
        c.animateBack(
          0.0,
          duration: _glideDuration(
            remainingFraction: remainingFraction,
            baseMs: reverseTransitionDuration.inMilliseconds,
            velocityPxPerSec: _dismissVelocity,
          ),
          curve: Curves.easeOutCubic,
        ),
      );
      _dismissVelocity = 0.0;
    }
    return popped;
  }

  /// Begins a 1:1 finger-linked drag on this route.
  void startDrag() {
    if (_isUserDragging) return;
    _isUserDragging = true;
    controller?.stop();
    navigator?.didStartUserGesture();
  }

  /// Updates the route position by [deltaFraction] (positive = upward/open,
  /// negative = downward/close).
  void updateDrag(double deltaFraction) {
    final c = controller;
    if (c == null) return;
    c.value = (c.value + deltaFraction).clamp(0.0, 1.0);
  }

  /// Finishes an interactive drag, smoothly gliding either to open (`1.0`) or
  /// collapsed into the mini-player bar (`0.0`) from the exact current frame.
  void endDrag({required bool open, double velocityPxPerSec = 0.0}) {
    final c = controller;
    if (_isUserDragging) {
      _isUserDragging = false;
      navigator?.didStopUserGesture();
    }
    if (c == null) return;

    if (open) {
      final remaining = (1.0 - c.value).clamp(0.0, 1.0);
      unawaited(
        c.animateTo(
          1.0,
          duration: _glideDuration(
            remainingFraction: remaining,
            baseMs: transitionDuration.inMilliseconds,
            velocityPxPerSec: velocityPxPerSec,
          ),
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      _dismissVelocity = velocityPxPerSec;
      if (isCurrent) {
        navigator?.pop();
      }
    }
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return const PlayerPage();
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (ctx, sheetChild) => buildPlayerSheetFrame(
        context: ctx,
        progress: animation.value,
        sourceRect: sourceRect,
        child: sheetChild!,
      ),
    );
  }
}

/// Manages an interactive swipe-up expansion directly from the mini-player bar
/// using a temporary [OverlayEntry] so Flutter's [Navigator] never cancels the
/// active pointer gesture mid-drag. Hands off seamlessly to [PlayerSheetRoute].
class InteractivePlayerSheetDrag {
  InteractivePlayerSheetDrag._({
    required BuildContext context,
    required TickerProvider vsync,
    Rect? sourceRect,
  }) : _context = context,
       _sourceRect = sourceRect,
       _controller = AnimationController(
         vsync: vsync,
         value: 0.0,
         duration: const Duration(milliseconds: 240),
       ) {
    _entry = OverlayEntry(
      builder: (overlayCtx) => AnimatedBuilder(
        animation: _controller,
        child: const IgnorePointer(child: PlayerPage()),
        builder: (_, child) => buildPlayerSheetFrame(
          context: overlayCtx,
          progress: _controller.value,
          sourceRect: _sourceRect,
          child: child!,
        ),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(_entry!);
  }

  final BuildContext _context;
  final Rect? _sourceRect;
  final AnimationController _controller;
  OverlayEntry? _entry;
  bool _disposed = false;

  double get progress => _controller.value;

  static InteractivePlayerSheetDrag start({
    required BuildContext context,
    required TickerProvider vsync,
    Rect? sourceRect,
  }) {
    return InteractivePlayerSheetDrag._(
      context: context,
      vsync: vsync,
      sourceRect: sourceRect,
    );
  }

  void update(double deltaFraction) {
    if (_disposed) return;
    _controller.value = (_controller.value + deltaFraction).clamp(0.0, 1.0);
  }

  void finish({required bool open, double velocityPxPerSec = 0.0}) {
    if (_disposed) return;
    if (open && _context.mounted) {
      final handoffProgress = _controller.value;
      unawaited(
        Navigator.of(_context).push<void>(
          PlayerSheetRoute(
            initialProgress: handoffProgress,
            initialVelocity: velocityPxPerSec,
            sourceRect: _sourceRect,
          ),
        ),
      );
      dispose();
      return;
    }

    final remaining = _controller.value.clamp(0.0, 1.0);
    unawaited(
      _controller
          .animateBack(
            0.0,
            duration: _glideDuration(
              remainingFraction: remaining,
              baseMs: 220,
              velocityPxPerSec: velocityPxPerSec,
            ),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(dispose),
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _entry?.remove();
    _entry = null;
    _controller.dispose();
  }
}

/// Opens [PlayerPage] expanding smoothly out of [sourceRect] (the mini-player bar).
Future<void> showPlayerSheet(BuildContext context, {Rect? sourceRect}) {
  return Navigator.of(context)
      .push<void>(PlayerSheetRoute(sourceRect: sourceRect));
}
