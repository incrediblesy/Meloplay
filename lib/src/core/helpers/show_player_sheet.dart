import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/features/player/presentation/player_page.dart';

/// Opens [PlayerPage] via a [PageRouteBuilder] so Hero transitions (e.g.
/// `now_playing_artwork`) animate smoothly from the mini-player into Now Playing.
Future<void> showPlayerSheet(BuildContext context) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (context, animation, secondaryAnimation) =>
          const PlayerPage(),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curveTween = CurveTween(curve: Curves.easeOutCubic);
        return SlideTransition(
          position: animation.drive(
            Tween<Offset>(
              begin: const Offset(0, 0.14),
              end: Offset.zero,
            ).chain(curveTween),
          ),
          child: FadeTransition(
            opacity: animation.drive(curveTween),
            child: child,
          ),
        );
      },
    ),
  );
}
