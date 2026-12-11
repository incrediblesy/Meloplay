import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/player_sheet_controller.dart';
import 'package:meloplay/src/features/playback/presentation/player_page.dart';

const _openDuration = Duration(milliseconds: 260);
const _closeDuration = Duration(milliseconds: 220);

Duration _settleDuration(Duration duration, double distance, double velocity) {
  final speedBoost = (velocity.abs() / 1800.0).clamp(0.0, 0.55);
  final ms = (duration.inMilliseconds * distance * (1.0 - speedBoost)).round();
  return Duration(milliseconds: ms.clamp(90, duration.inMilliseconds));
}

/// Shared container-transform frame used by both [PlayerSheetRoute] and
/// [InteractivePlayerSheetDrag] so [PlayerPage] expands directly out of the
/// mini-player bar and collapses back behind it.
Widget buildPlayerSheetFrame({
  required BuildContext context,
  required double progress,
  required Widget child,
  Rect? sourceRect,
  double sourceBorderRadius = 16.0,
  Widget? sourceOverlay,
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
  final cornerRadius = lerpDouble(sourceBorderRadius, 0.0, v) ?? 0.0;
  final scrimAlpha = v * 0.42;

  // Mini-player surface & controls sit in front of the collapsing sheet near
  // v = 0.0 so the player page tucks behind the bottom bar, then cross-fade
  // smoothly away as the full player expands.
  final overlayOpacity = (1.0 - (v / 0.20)).clamp(0.0, 1.0);

  final sheet = ClipRRect(
    borderRadius: BorderRadius.circular(cornerRadius),
    child: Stack(
      fit: StackFit.expand,
      children: [
        OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: size.width,
          maxWidth: size.width,
          minHeight: size.height,
          maxHeight: size.height,
          child: TickerMode(enabled: v == 1.0, child: child),
        ),
        if (sourceOverlay != null &&
            sourceRect != null &&
            overlayOpacity > 0.001)
          Positioned(
            top: 0,
            left: origin.left - currentRect.left,
            width: origin.width,
            height: origin.height,
            child: IgnorePointer(
              child: Opacity(opacity: overlayOpacity, child: sourceOverlay),
            ),
          ),
      ],
    ),
  );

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
/// of the mini-player bar with a finger-linked drag in either direction.
class PlayerSheetRoute extends PageRoute<void> {
  PlayerSheetRoute({
    this.initialProgress = 0.0,
    this.initialVelocity = 0.0,
    this.sourceRect,
    this.sourceBorderRadius = 16.0,
    this.sourceOverlay,
    this.sourceAnchor,
    this.sheetController,
    this.reduceMotion = false,
  });

  /// Starting animation progress (`0.0` for tap-to-open, or the exact drag
  /// fraction when handed off from [InteractivePlayerSheetDrag]).
  final double initialProgress;

  /// Vertical fling velocity (px/s) when handed off from an interactive drag.
  final double initialVelocity;

  /// Screen-space rectangle of the mini-player bar to expand from / collapse into.
  final Rect? sourceRect;

  /// Corner radius of the mini-player bar when collapsed.
  final double sourceBorderRadius;

  /// Non-interactive mini-player card layered at the top of the expanding
  /// container so [PlayerPage] morphs seamlessly out of / behind the bar.
  final Widget? sourceOverlay;

  /// The specific mini-player anchor that originated this transition.
  final PlayerSheetAnchor? sourceAnchor;

  /// App-wide coordinator notified on every animation tick.
  final PlayerSheetController? sheetController;
  final bool reduceMotion;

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
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : _openDuration;

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : _closeDuration;

  void _syncProgress() {
    final c = controller;
    if (c == null) return;
    sheetController?.updateProgress(c.value, anchor: sourceAnchor);
  }

  TickerFuture _settleOpen(AnimationController controller, double velocity) {
    return controller.animateTo(
      1.0,
      duration: reduceMotion
          ? Duration.zero
          : _settleDuration(_openDuration, 1.0 - controller.value, velocity),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void install() {
    super.install();
    controller?.addListener(_syncProgress);
  }

  @override
  void dispose() {
    if (_isUserDragging) {
      _isUserDragging = false;
      navigator?.didStopUserGesture();
    }
    controller?.removeListener(_syncProgress);
    sheetController?.resetProgress(anchor: sourceAnchor);
    super.dispose();
  }

  @override
  TickerFuture didPush() {
    final future = super.didPush();
    final c = controller;
    if (c == null || reduceMotion) return future;
    c.value = initialProgress.clamp(0.0, 1.0);
    _syncProgress();
    return _settleOpen(c, initialVelocity);
  }

  @override
  bool didPop(void result) {
    final popped = super.didPop(result);
    final c = controller;
    if (popped && c != null && !reduceMotion) {
      final v = _dismissVelocity;
      _dismissVelocity = 0.0;
      if (c.value < _kMinDragValue) {
        // Guarantee a real reverse transition so `dismissed` is emitted.
        c.value = _kMinDragValue;
      }
      // Always use `animateBack(0.0)` on TransitionRoute's controller during
      // `didPop` so `AnimationStatus.dismissed` is guaranteed to fire and
      // remove the route's ModalBarrier from Navigator.
      unawaited(
        c.animateBack(
          0.0,
          duration: _settleDuration(_closeDuration, c.value, v),
          curve: Curves.easeOutCubic,
        ),
      );
    }
    return popped;
  }

  /// Lowest controller value allowed while the user is dragging. Setting the
  /// controller to exactly `0.0` reports `AnimationStatus.dismissed` while the
  /// route is still active; the subsequent `pop()` -> `reverse()` then starts
  /// from `0.0`, emits no new status, and `Navigator.finalizeRoute` never runs,
  /// leaving an invisible `ModalBarrier` that freezes the whole app.
  static const double _kMinDragValue = 0.002;

  /// Begins a 1:1 finger-linked drag on this route.
  void startDrag() {
    if (_isUserDragging || !isCurrent) return;
    _isUserDragging = true;
    controller?.stop();
    navigator?.didStartUserGesture();
  }

  /// Updates the route position by [deltaFraction] (positive = upward/open,
  /// negative = downward/close).
  void updateDrag(double deltaFraction) {
    if (!_isUserDragging || !isCurrent) return;
    final c = controller;
    if (c == null) return;
    c.value = (c.value + deltaFraction).clamp(_kMinDragValue, 1.0);
  }

  /// Settles from the exact current drag position.
  void endDrag({required bool open, double velocityPxPerSec = 0.0}) {
    final c = controller;
    if (_isUserDragging) {
      _isUserDragging = false;
      navigator?.didStopUserGesture();
    }
    if (c == null || !isCurrent) return;

    if (open) {
      unawaited(_settleOpen(c, velocityPxPerSec));
    } else {
      _dismissVelocity = velocityPxPerSec;
      if (c.value < _kMinDragValue) {
        c.value = _kMinDragValue;
      }
      navigator?.pop();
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
      child: RepaintBoundary(child: child),
      builder: (ctx, sheetChild) => IgnorePointer(
        ignoring: !isCurrent,
        child: buildPlayerSheetFrame(
          context: ctx,
          progress: animation.value,
          sourceRect: sourceRect,
          sourceBorderRadius: sourceBorderRadius,
          sourceOverlay: sourceOverlay,
          child: sheetChild!,
        ),
      ),
    );
  }
}

/// Manages an interactive swipe-up expansion directly from the mini-player bar
/// using a temporary [OverlayEntry] so Flutter's [Navigator] never cancels the
/// active pointer gesture mid-drag. Hands off seamlessly to [PlayerSheetRoute]
/// while keeping [PlayerSheetController.progress] continuous across the handoff.
class InteractivePlayerSheetDrag {
  InteractivePlayerSheetDrag._({
    required BuildContext context,
    required TickerProvider vsync,
    Rect? sourceRect,
    double sourceBorderRadius = 16.0,
    Widget? sourceOverlay,
    PlayerSheetAnchor? sourceAnchor,
  }) : _context = context,
       _sourceRect = sourceRect,
       _sourceBorderRadius = sourceBorderRadius,
       _sourceOverlay = sourceOverlay,
       _sourceAnchor = sourceAnchor,
       _sheetController = PlayerSheetScope.maybeOf(context),
       _reduceMotion = MediaQuery.disableAnimationsOf(context),
       _controller = AnimationController(
         vsync: vsync,
         value: 0.0,
         duration: const Duration(milliseconds: 280),
       ) {
    _controller.addListener(_syncProgress);
    _entry = OverlayEntry(
      builder: (overlayCtx) => AnimatedBuilder(
        animation: _controller,
        child: const RepaintBoundary(child: IgnorePointer(child: PlayerPage())),
        builder: (_, child) => buildPlayerSheetFrame(
          context: overlayCtx,
          progress: _controller.value,
          sourceRect: _sourceRect,
          sourceBorderRadius: _sourceBorderRadius,
          sourceOverlay: _sourceOverlay,
          child: child!,
        ),
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(_entry!);
  }

  final BuildContext _context;
  final Rect? _sourceRect;
  final double _sourceBorderRadius;
  final Widget? _sourceOverlay;
  final PlayerSheetAnchor? _sourceAnchor;
  final PlayerSheetController? _sheetController;
  final bool _reduceMotion;
  final AnimationController _controller;
  OverlayEntry? _entry;
  bool _disposed = false;
  bool _handedOff = false;

  double get progress => _controller.value;

  void _syncProgress() {
    if (_disposed || _handedOff) return;
    _sheetController?.updateProgress(_controller.value, anchor: _sourceAnchor);
  }

  static InteractivePlayerSheetDrag start({
    required BuildContext context,
    required TickerProvider vsync,
    Rect? sourceRect,
    double sourceBorderRadius = 16.0,
    Widget? sourceOverlay,
    PlayerSheetAnchor? sourceAnchor,
  }) {
    return InteractivePlayerSheetDrag._(
      context: context,
      vsync: vsync,
      sourceRect: sourceRect,
      sourceBorderRadius: sourceBorderRadius,
      sourceOverlay: sourceOverlay,
      sourceAnchor: sourceAnchor,
    );
  }

  void update(double deltaFraction) {
    if (_disposed) return;
    _controller.value = (_controller.value + deltaFraction).clamp(0.0, 1.0);
  }

  void finish({required bool open, double velocityPxPerSec = 0.0}) {
    if (_disposed) return;
    if (open && _context.mounted) {
      _handedOff = true;
      final handoffProgress = _controller.value;
      // Remove the drag overlay immediately so it never renders for a frame
      // simultaneously with the newly pushed PlayerSheetRoute.
      _entry?.remove();
      _entry = null;
      unawaited(
        Navigator.of(_context).push<void>(
          PlayerSheetRoute(
            initialProgress: handoffProgress,
            initialVelocity: velocityPxPerSec,
            sourceRect: _sourceRect,
            sourceBorderRadius: _sourceBorderRadius,
            sourceOverlay: _sourceOverlay,
            sourceAnchor: _sourceAnchor,
            sheetController: _sheetController,
            reduceMotion: _reduceMotion,
          ),
        ),
      );
      WidgetsBinding.instance.addPostFrameCallback((_) => dispose());
      return;
    }

    unawaited(
      _controller
          .animateBack(
            0.0,
            duration: _reduceMotion
                ? Duration.zero
                : _settleDuration(
                    _closeDuration,
                    _controller.value,
                    velocityPxPerSec,
                  ),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(dispose),
    );
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _controller.removeListener(_syncProgress);
    if (!_handedOff) {
      _sheetController?.resetProgress(anchor: _sourceAnchor);
    }
    _entry?.remove();
    _entry = null;
    _controller.dispose();
  }
}

/// Opens [PlayerPage] expanding smoothly out of [sourceRect] (or the topmost
/// registered mini-player anchor when [sourceRect] is omitted).
Future<void> showPlayerSheet(
  BuildContext context, {
  Rect? sourceRect,
  double? sourceBorderRadius,
  Widget? sourceOverlay,
  PlayerSheetAnchor? sourceAnchor,
}) {
  final controller = PlayerSheetScope.maybeOf(context);
  final snapshot = sourceRect == null
      ? controller?.captureSourceSnapshot()
      : null;

  return Navigator.of(context).push<void>(
    PlayerSheetRoute(
      sourceRect: sourceRect ?? snapshot?.barRect,
      sourceBorderRadius: sourceBorderRadius ?? snapshot?.barRadius ?? 16.0,
      sourceOverlay: sourceOverlay ?? snapshot?.overlay,
      sourceAnchor: sourceAnchor ?? snapshot?.anchor,
      sheetController: controller,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    ),
  );
}
