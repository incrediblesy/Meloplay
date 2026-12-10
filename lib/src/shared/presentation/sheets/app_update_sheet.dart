import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/updates/update_check_service.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:url_launcher/url_launcher.dart';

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
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 200),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ThemeColors.cardSurface(sheetContext),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: ThemeColors.borderColor(sheetContext),
                ),
              ),
              child: SingleChildScrollView(
                child: Text(
                  info.releaseNotes,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: colorScheme.onSurface.withValues(alpha: 0.82),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(42),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  l10n.tr('later'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () async {
                  Navigator.of(sheetContext).pop();
                  final target = info.downloadUrl ?? info.releaseUrl;
                  final uri = Uri.tryParse(target);
                  if (uri == null ||
                      !await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      )) {
                    if (context.mounted) {
                      AppSnackBar.show(
                        context,
                        l10n.tr('couldNotOpenLink'),
                        isError: true,
                      );
                    }
                  }
                },
                icon: const Icon(Icons.download_rounded, size: 18),
                label: Text(
                  l10n.tr('downloadUpdate'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(42),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
