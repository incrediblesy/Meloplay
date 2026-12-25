import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';

/// Full-surface loading state with optional semantics message.
class AppLoadingView extends StatelessWidget {
  const AppLoadingView({super.key, this.message, this.compact = false});

  final String? message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final indicator = SizedBox(
      width: compact ? AppSizing.size20 : AppSizing.size28,
      height: compact ? AppSizing.size20 : AppSizing.size28,
      child: CircularProgressIndicator(
        strokeWidth: compact ? AppSizing.strokeThick : AppSizing.strokeMedium,
      ),
    );
    final content = message == null
        ? indicator
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              indicator,
              const SizedBox(height: AppSpacing.smMd),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppSizing.font13,
                  color: ThemeColors.onSurfaceMuted(context),
                ),
              ),
            ],
          );
    return Semantics(
      liveRegion: true,
      label: message,
      child: Center(child: content),
    );
  }
}

/// Small inline spinner used inside buttons, rows, and compact sheets.
class AppInlineSpinner extends StatelessWidget {
  const AppInlineSpinner({super.key, this.size = AppSizing.size18, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CircularProgressIndicator(
        strokeWidth: AppSizing.strokeThick,
        color: color,
      ),
    );
  }
}

/// Shared error state with an optional retry action.
class AppErrorState extends StatelessWidget {
  const AppErrorState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.error_outline_rounded,
    this.onRetry,
    this.retryLabel,
  });

  final String title;
  final String? message;
  final IconData icon;
  final VoidCallback? onRetry;
  final String? retryLabel;

  @override
  Widget build(BuildContext context) {
    return EmptyStateView(
      icon: icon,
      title: title,
      subtitle: message,
      action: onRetry != null && retryLabel != null
          ? FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(retryLabel!),
            )
          : null,
    );
  }
}
