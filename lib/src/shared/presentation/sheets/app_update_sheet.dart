import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/updates/update_check_service.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sheet_actions.dart';

/// Displays a clean bottom sheet when a newer release of Meloplay is available.
Future<void> showAppUpdateSheet(BuildContext context, AppUpdateInfo info) {
  final l10n = AppLocalizations.of(context);
  final colorScheme = Theme.of(context).colorScheme;

  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('updateAvailable'),
    subtitle: 'v${info.currentVersion} → v${info.latestVersion}',
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (info.releaseNotes.isNotEmpty) ...[
          Text(
            info.releaseNotes,
            style: TextStyle(
              fontSize: AppSizing.font13,
              height: AppSizing.lineHeightApp,
              color: colorScheme.onSurface.withValues(alpha: 0.82),
            ),
          ),
          const SizedBox(height: AppSpacing.mdSm),
        ],
        AppSheetActions(
          stacked: false,
          primaryFlex: 2,
          secondaryLabel: l10n.tr('later'),
          onSecondary: () => Navigator.of(sheetContext).pop(),
          primaryLabel: l10n.tr('downloadUpdate'),
          primaryIcon: Icons.download_rounded,
          onPrimary: () async {
            Navigator.of(sheetContext).pop();
            final target = info.downloadUrl ?? info.releaseUrl;
            final uri = Uri.tryParse(target);
            if (uri == null ||
                !UpdateCheckService.isTrustedOfficialUrl(target) ||
                !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
              if (context.mounted) {
                AppSnackBar.show(
                  context,
                  l10n.tr('couldNotOpenLink'),
                  isError: true,
                );
              }
            }
          },
        ),
      ],
    ),
  );
}
