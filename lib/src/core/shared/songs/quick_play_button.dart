import 'package:material_ui/material_ui.dart';

/// Circular quick-play overlay button used on album and artist grid cards.
class QuickPlayButton extends StatelessWidget {
  const QuickPlayButton({
    super.key,
    required this.onTap,
    this.iconSize = 20,
    this.padding = const EdgeInsets.all(7),
  });

  final VoidCallback onTap;
  final double iconSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: colorScheme.primaryContainer.withValues(alpha: 0.92),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Icon(
            Icons.play_arrow_rounded,
            size: iconSize,
            color: colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}
