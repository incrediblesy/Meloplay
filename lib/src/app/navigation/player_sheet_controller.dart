import 'package:material_ui/material_ui.dart';

/// Live geometry anchor registered by a mounted mini-player bar so the
/// expandable player sheet can morph out of (and back behind) the active bar
/// even when opened from a song tile or featured card.
class PlayerSheetAnchor {
  const PlayerSheetAnchor({
    required this.measureBarRect,
    required this.barRadius,
    required this.isQueueRoute,
    required this.buildOverlay,
  });

  final Rect? Function() measureBarRect;
  final double Function() barRadius;
  final bool isQueueRoute;
  final Widget Function() buildOverlay;
}

/// Captured geometry snapshot of the mini-player bar at the moment a sheet
/// transition begins.
class PlayerSheetSourceSnapshot {
  const PlayerSheetSourceSnapshot({
    required this.anchor,
    required this.barRect,
    required this.barRadius,
    required this.isQueueRoute,
    required this.overlay,
  });

  final PlayerSheetAnchor anchor;
  final Rect barRect;
  final double barRadius;
  final bool isQueueRoute;
  final Widget overlay;
}

/// App-wide coordinator for the expandable player sheet transition.
///
/// Tracks the continuous `0.0 -> 1.0` expansion progress so the underlying
/// app shell (`HomePage`, bottom `NavigationBar`, `PlayerBottomAppBar`),
/// the expanding container, and `PlayerPage`'s staggered reveal stay
/// frame-locked together across all `PlayerStyle`s.
class PlayerSheetController {
  /// Continuous sheet expansion progress: `0.0` = collapsed mini-player,
  /// `1.0` = full-screen `PlayerPage`.
  final ValueNotifier<double> progress = ValueNotifier<double>(0.0);

  /// The specific mini-player anchor currently driving the active sheet
  /// transition, so bars on other routes (e.g. AlbumPage pushed from PlayerPage)
  /// never hide themselves.
  final ValueNotifier<PlayerSheetAnchor?> activeSourceAnchor =
      ValueNotifier<PlayerSheetAnchor?>(null);

  /// True while the current transition is anchored to a live mini-player bar.
  bool get hasActiveSourceAnchor => activeSourceAnchor.value != null;

  final List<PlayerSheetAnchor> _anchors = <PlayerSheetAnchor>[];

  void registerAnchor(PlayerSheetAnchor anchor) {
    _anchors.remove(anchor);
    _anchors.add(anchor);
  }

  void unregisterAnchor(PlayerSheetAnchor anchor) {
    _anchors.remove(anchor);
  }

  /// Captures the topmost visible mini-player bar's screen geometry.
  PlayerSheetSourceSnapshot? captureSourceSnapshot() {
    for (var i = _anchors.length - 1; i >= 0; i--) {
      final anchor = _anchors[i];
      final barRect = anchor.measureBarRect();
      if (barRect != null && !barRect.isEmpty) {
        return PlayerSheetSourceSnapshot(
          anchor: anchor,
          barRect: barRect,
          barRadius: anchor.barRadius(),
          isQueueRoute: anchor.isQueueRoute,
          overlay: anchor.buildOverlay(),
        );
      }
    }
    return null;
  }

  void updateProgress(double value, {PlayerSheetAnchor? anchor}) {
    final clamped = value.clamp(0.0, 1.0);
    if (progress.value != clamped) {
      progress.value = clamped;
    }
    if (anchor != null && activeSourceAnchor.value != anchor) {
      activeSourceAnchor.value = anchor;
    }
  }

  void resetProgress({PlayerSheetAnchor? anchor}) {
    if (anchor != null && activeSourceAnchor.value != anchor) {
      return;
    }
    if (progress.value != 0.0) {
      progress.value = 0.0;
    }
    if (activeSourceAnchor.value != null) {
      activeSourceAnchor.value = null;
    }
  }

  void dispose() {
    _anchors.clear();
    progress.dispose();
    activeSourceAnchor.dispose();
  }
}

/// Provides [PlayerSheetController] across the widget tree.
class PlayerSheetScope extends InheritedWidget {
  const PlayerSheetScope({
    super.key,
    required this.controller,
    required super.child,
  });

  final PlayerSheetController controller;

  static PlayerSheetController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<PlayerSheetScope>()
        ?.controller;
  }

  static PlayerSheetController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(controller != null, 'No PlayerSheetScope found in context.');
    return controller!;
  }

  @override
  bool updateShouldNotify(PlayerSheetScope oldWidget) =>
      controller != oldWidget.controller;
}
