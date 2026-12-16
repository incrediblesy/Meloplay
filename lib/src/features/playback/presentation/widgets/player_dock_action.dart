import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// A secondary player action with a 48dp touch target and accessible label.
class PlayerDockAction extends StatelessWidget {
  const PlayerDockAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = isActive
        ? colors.primary
        : colors.onSurface.withValues(alpha: 0.72);
    return Semantics(
      button: true,
      selected: isActive,
      label: label,
      child: Tooltip(
        message: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: SizedBox(
            width: 48,
            height: 48,
            child: Align(
              alignment: const Alignment(0, 0.7),
              child: Icon(icon, size: 22, color: foreground),
            ),
          ),
        ),
      ),
    );
  }
}
