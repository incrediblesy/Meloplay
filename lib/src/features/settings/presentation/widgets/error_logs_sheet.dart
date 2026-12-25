import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:share_plus/share_plus.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sheet_actions.dart';

/// Bottom sheet content for inspecting, exporting, and clearing [ErrorLogger]
/// diagnostic logs.
class ErrorLogsSheetContent extends StatefulWidget {
  const ErrorLogsSheetContent({super.key, this.logger});

  final ErrorLogger? logger;

  @override
  State<ErrorLogsSheetContent> createState() => _ErrorLogsSheetContentState();
}

class _ErrorLogsSheetContentState extends State<ErrorLogsSheetContent> {
  String _logText = '';
  bool _isLoading = true;
  bool _isBusy = false;

  ErrorLogger get _logger => widget.logger ?? ErrorLogger.instance;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLog());
  }

  Future<void> _loadLog() async {
    try {
      final text = await _logger.readRedactedLog();
      if (!mounted) return;
      setState(() {
        _logText = text.trim();
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _logText = '';
        _isLoading = false;
      });
    }
  }

  Future<void> _exportLogs() async {
    if (_isBusy || _logText.isEmpty) return;
    setState(() => _isBusy = true);
    try {
      final redacted = File(
        '${Directory.systemTemp.path}/meloplay_redacted_errors.log',
      );
      await redacted.writeAsString(_logText, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(redacted.path)],
          subject: 'Meloplay Error Logs',
        ),
      );
    } catch (_) {
      // Ignore share sheet cancellation/errors.
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _clearLogs() async {
    if (_isBusy || _logText.isEmpty) return;
    setState(() => _isBusy = true);
    try {
      await _logger.clear();
      if (!mounted) return;
      setState(() => _logText = '');
      AppSnackBar.show(context, AppLocalizations.of(context).tr('logsCleared'));
    } catch (_) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('logsClearFailed'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.lgXl),
        child: AppLoadingView(),
      );
    }

    final hasLogs = _logText.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          constraints: const BoxConstraints(maxHeight: 260, minHeight: 96),
          padding: const EdgeInsets.all(AppSpacing.smMd),
          decoration: BoxDecoration(
            color: ThemeColors.surfaceColor(context),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: ThemeColors.borderColor(context)),
          ),
          child: hasLogs
              ? SingleChildScrollView(
                  child: SelectableText(
                    _logText,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: AppSizing.font11,
                      height: AppSizing.lineHeightSnug,
                      color: colorScheme.onSurface.withValues(alpha: 0.85),
                    ),
                  ),
                )
              : Center(
                  child: Text(
                    l10n.tr('noErrorLogs'),
                    style: TextStyle(
                      fontSize: AppSizing.font13,
                      color: colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppSheetActions(
          stacked: false,
          secondaryLabel: l10n.tr('clearLogs'),
          secondaryIcon: Icons.delete_outline_rounded,
          onSecondary: hasLogs && !_isBusy ? _clearLogs : null,
          primaryLabel: l10n.tr('exportLogs'),
          primaryIcon: Icons.ios_share_rounded,
          onPrimary: hasLogs && !_isBusy ? _exportLogs : null,
        ),
      ],
    );
  }
}
