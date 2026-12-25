import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Consistent empty-state placeholder across library and playlist screens.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: AppSizing.size56,
              color: colorScheme.onSurface.withValues(alpha: 0.35),
            ),
            const SizedBox(height: AppSpacing.smMd),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppSizing.font18,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface.withValues(alpha: 0.75),
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xsSm),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppSizing.font13,
                  color: colorScheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.md),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}
