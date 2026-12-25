import 'package:material_ui/material_ui.dart';

/// Scaffold wrapper for custom full-bleed surfaces that opt out of standard
/// app-bar chrome while keeping background, resize, and navigation-bar
/// behavior consistent across Player, Home, and other immersive pages.
class ImmersiveScaffold extends StatelessWidget {
  const ImmersiveScaffold({
    super.key,
    required this.body,
    this.backgroundColor,
    this.bottomNavigationBar,
    this.resizeToAvoidBottomInset = true,
    this.extendBody = false,
  });

  final Widget body;
  final Color? backgroundColor;
  final Widget? bottomNavigationBar;
  final bool resizeToAvoidBottomInset;
  final bool extendBody;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      extendBody: extendBody,
      body: body,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
