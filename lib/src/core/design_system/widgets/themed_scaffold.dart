import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

/// Shared themed scaffold with Meloplay's gradient background and consistent AppBar.
class ThemedScaffold extends StatelessWidget {
  const ThemedScaffold({
    super.key,
    this.title,
    this.titleWidget,
    this.actions,
    this.leading,
    required this.body,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.drawer,
    this.padding = EdgeInsets.zero,
    this.extendBody = false,
  });

  final String? title;
  final Widget? titleWidget;
  final List<Widget>? actions;
  final Widget? leading;
  final Widget body;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final Widget? drawer;
  final EdgeInsetsGeometry padding;
  final bool extendBody;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: extendBody,
      extendBodyBehindAppBar: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: drawer,
      appBar: (title != null || titleWidget != null || actions != null)
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              leading: leading,
              title: titleWidget ?? (title != null ? Text(title!) : null),
              actions: actions,
            )
          : null,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: ThemeColors.gradient(context)),
        child: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            bottom: !extendBody,
            child: SizedBox.expand(
              child: Padding(padding: padding, child: body),
            ),
          ),
        ),
      ),
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}
