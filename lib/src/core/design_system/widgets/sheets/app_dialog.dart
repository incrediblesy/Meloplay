import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Displays a consistent Material 3 confirmation dialog.
/// Returns `true` if confirmed, `false`/`null` otherwise.
Future<bool> showAppConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  String? confirmLabel,
  String? cancelLabel,
  bool isDestructive = false,
  IconData? icon,
}) async {
  final colorScheme = Theme.of(context).colorScheme;
  final l10n = AppLocalizations.of(context);
  final resolvedConfirm = confirmLabel ?? l10n.tr('confirm');
  final resolvedCancel = cancelLabel ?? l10n.tr('cancel');

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      icon: icon != null
          ? Icon(
              icon,
              size: AppSizing.size28,
              color: isDestructive ? colorScheme.error : colorScheme.primary,
            )
          : null,
      title: Text(
        title,
        style: const TextStyle(
          fontSize: AppSizing.font20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      content: Text(
        message,
        style: TextStyle(
          fontSize: AppSizing.font14,
          height: AppSizing.lineHeightSnug,
          color: colorScheme.onSurface.withValues(alpha: 0.78),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lgSm,
        AppSpacing.xs,
        AppSpacing.lgSm,
        AppSpacing.mdLg,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(resolvedCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: isDestructive
              ? FilledButton.styleFrom(
                  backgroundColor: colorScheme.error,
                  foregroundColor: colorScheme.onError,
                )
              : null,
          child: Text(resolvedConfirm),
        ),
      ],
    ),
  );

  return result ?? false;
}

/// Displays a consistent Material 3 single-line text input dialog.
/// Returns the trimmed input string if submitted, or `null` if cancelled.
Future<String?> showAppTextInputDialog({
  required BuildContext context,
  required String title,
  required String hintText,
  String initialValue = '',
  String? confirmLabel,
  String? cancelLabel,
  TextInputType? keyboardType,
}) {
  final l10n = AppLocalizations.of(context);
  return showDialog<String>(
    context: context,
    builder: (_) => _AppTextInputDialog(
      title: title,
      hintText: hintText,
      initialValue: initialValue,
      confirmLabel: confirmLabel ?? l10n.tr('save'),
      cancelLabel: cancelLabel ?? l10n.tr('cancel'),
      keyboardType: keyboardType,
    ),
  );
}

class _AppTextInputDialog extends StatefulWidget {
  const _AppTextInputDialog({
    required this.title,
    required this.hintText,
    required this.initialValue,
    required this.confirmLabel,
    required this.cancelLabel,
    this.keyboardType,
  });

  final String title;
  final String hintText;
  final String initialValue;
  final String confirmLabel;
  final String cancelLabel;
  final TextInputType? keyboardType;

  @override
  State<_AppTextInputDialog> createState() => _AppTextInputDialogState();
}

class _AppTextInputDialogState extends State<_AppTextInputDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      Navigator.of(context).pop(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canSubmit = _controller.text.trim().isNotEmpty;

    return AlertDialog(
      scrollable: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      title: Text(
        widget.title,
        style: const TextStyle(
          fontSize: AppSizing.font20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        keyboardType: widget.keyboardType,
        textCapitalization: widget.keyboardType == TextInputType.number
            ? TextCapitalization.none
            : TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: widget.hintText,
          filled: true,
          fillColor: isDark
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.black.withValues(alpha: 0.045),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            borderSide: BorderSide(
              color: colorScheme.primary,
              width: AppSizing.strokeMedium,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.mdSm,
            vertical: AppSpacing.mdSm,
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSpacing.lgSm,
        AppSpacing.xs,
        AppSpacing.lgSm,
        AppSpacing.mdLg,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          onPressed: canSubmit ? _submit : null,
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
