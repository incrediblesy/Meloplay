import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Consistent, theme-aware SnackBar helper for UI feedback.
class AppSnackBar {
  const AppSnackBar._();

  static void show(
    BuildContext context,
    String message, {
    bool isError = false,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final colorScheme = Theme.of(context).colorScheme;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: TextStyle(
              color: isError
                  ? colorScheme.onError
                  : colorScheme.onInverseSurface,
              fontWeight: FontWeight.w500,
            ),
          ),
          action: actionLabel != null && onAction != null
              ? SnackBarAction(
                  label: actionLabel,
                  textColor: isError
                      ? colorScheme.onError
                      : colorScheme.inversePrimary,
                  onPressed: onAction,
                )
              : null,
          backgroundColor: isError
              ? colorScheme.error
              : colorScheme.inverseSurface,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          margin: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.smMd,
          ),
          duration:
              duration ??
              Duration(seconds: isError || onAction != null ? 5 : 2),
        ),
      );
  }
}
