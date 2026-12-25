import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// A secondary player action with a 48dp touch target and accessible label.
class PlayerDockAction extends StatelessWidget {
  const PlayerDockAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = false,
    this.filled = true,
    this.iconOnly = false,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool isActive;
  final bool filled;
  final bool iconOnly;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = isActive
        ? colors.primary
        : colors.onSurfaceVariant.withValues(alpha: onTap == null ? 0.45 : 1);
    return Semantics(
      button: true,
      selected: isActive,
      enabled: onTap != null,
      label: tooltip ?? label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: tooltip ?? label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.xl),
            onTap: onTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onTap!();
                  },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Ink(
                  decoration: BoxDecoration(
                    color: !filled
                        ? Colors.transparent
                        : isActive
                        ? colors.primary.withValues(alpha: 0.13)
                        : colors.onSurface.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 40),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: iconOnly ? 0 : AppSpacing.sm,
                        vertical: AppSpacing.xsSm,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            icon,
                            size: iconOnly
                                ? AppSizing.size20
                                : AppSizing.size17,
                            color: foreground,
                          ),
                          if (!iconOnly) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: AppSizing.font11,
                                    color: foreground,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
