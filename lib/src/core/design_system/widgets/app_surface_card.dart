import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

/// Shared tonal card surface with consistent radius, border, and press state.
class AppSurfaceCard extends StatelessWidget {
  const AppSurfaceCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(AppSpacing.smMd),
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderRadius = AppRadius.card,
    this.selected = false,
    this.clipBehavior = Clip.antiAlias,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final double borderRadius;
  final bool selected;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final resolvedColor =
        color ??
        (selected
            ? ThemeColors.activeTrackSurface(context)
            : ThemeColors.surfaceSubtle(context));
    final radius = BorderRadius.circular(borderRadius);
    return Padding(
      padding: margin,
      child: Material(
        color: resolvedColor,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: selected
              ? BorderSide(color: colorScheme.primary.withValues(alpha: 0.45))
              : BorderSide.none,
        ),
        clipBehavior: clipBehavior,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
