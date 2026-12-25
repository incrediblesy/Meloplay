import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/features/lyrics/presentation/player_lyrics_view.dart';
import 'package:meloplay/src/features/playback/presentation/player_page.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

final _activePlayers = Expando<PageRouteBuilder<void>>();

Future<void> showPlayerSheet(BuildContext context) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final active = _activePlayers[navigator];
  if (active != null) {
    // A mini-player on a nested page can return to the existing player.
    if (active.isActive && !active.isCurrent) {
      navigator.popUntil((route) => identical(route, active));
    }
    return;
  }

  final instant = MediaQuery.disableAnimationsOf(context);
  final route = PageRouteBuilder<void>(
    settings: const RouteSettings(name: '/now-playing'),
    fullscreenDialog: true,
    transitionDuration: instant ? Duration.zero : AppMotion.standard,
    reverseTransitionDuration: instant ? Duration.zero : AppMotion.fast,
    pageBuilder: (_, _, _) => PlayerPage(
      lyricsBuilder: (context, song) => PlayerLyricsView(song: song),
    ),
    transitionsBuilder: (_, animation, _, child) => SlideTransition(
      position: animation
          .drive(CurveTween(curve: Curves.easeOutCubic))
          .drive(Tween(begin: const Offset(0, 1), end: Offset.zero)),
      child: child,
    ),
  );
  _activePlayers[navigator] = route;
  try {
    await navigator.push(route);
    await route.completed;
  } finally {
    _activePlayers[navigator] = null;
  }
}
