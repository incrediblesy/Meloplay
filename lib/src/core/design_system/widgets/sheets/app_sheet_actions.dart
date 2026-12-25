import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Consistent bottom-sheet footer actions with full-width 48dp targets.
class AppSheetActions extends StatelessWidget {
  const AppSheetActions({
    super.key,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.primaryIcon,
    this.secondaryIcon,
    this.isDestructive = false,
    this.isLoading = false,
    this.stacked = true,
    this.primaryFlex = 1,
  });

  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final IconData? primaryIcon;
  final IconData? secondaryIcon;
  final bool isDestructive;
  final bool isLoading;
  final bool stacked;
  final int primaryFlex;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final primaryStyle = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(AppSizing.buttonRegular),
      backgroundColor: isDestructive ? colorScheme.error : null,
      foregroundColor: isDestructive ? colorScheme.onError : null,
    );
    final primaryChild = isLoading
        ? const SizedBox.square(
            dimension: AppSizing.size18,
            child: CircularProgressIndicator(
              strokeWidth: AppSizing.strokeThick,
            ),
          )
        : (primaryIcon == null
              ? Text(primaryLabel, maxLines: 1, overflow: TextOverflow.ellipsis)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(primaryIcon, size: AppSizing.size18),
                    const SizedBox(width: AppSpacing.xsSm),
                    Flexible(
                      child: Text(
                        primaryLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ));
    final primary = FilledButton(
      onPressed: isLoading ? null : onPrimary,
      style: primaryStyle,
      child: primaryChild,
    );
    final secondary = secondaryLabel == null
        ? null
        : OutlinedButton(
            onPressed: isLoading ? null : onSecondary,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSizing.buttonRegular),
            ),
            child: secondaryIcon == null
                ? Text(
                    secondaryLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(secondaryIcon, size: AppSizing.size18),
                      const SizedBox(width: AppSpacing.xsSm),
                      Flexible(
                        child: Text(
                          secondaryLabel!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          );
    if (!stacked && secondary != null) {
      return Row(
        children: [
          Expanded(child: secondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(flex: primaryFlex, child: primary),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (secondary != null) ...[
          secondary,
          const SizedBox(height: AppSpacing.sm),
        ],
        primary,
      ],
    );
  }
}
