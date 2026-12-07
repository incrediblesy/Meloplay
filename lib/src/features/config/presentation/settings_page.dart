import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/storage/backup_service.dart';
import 'package:meloplay/src/core/services/update_check_service.dart';
import 'package:meloplay/src/core/shared/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/sheets/app_update_sheet.dart';
import 'package:meloplay/src/core/shared/sheets/sleep_timer_dialog.dart';
import 'package:meloplay/src/core/shared/layout/themed_scaffold.dart';
import 'package:meloplay/src/features/config/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/config/presentation/widgets/developer_card.dart';
import 'package:meloplay/src/features/config/presentation/widgets/error_logs_sheet.dart';
import 'package:meloplay/src/features/config/presentation/widgets/language_tile.dart';
import 'package:meloplay/src/features/config/presentation/widgets/restore_backup_sheet.dart';
import 'package:meloplay/src/features/config/presentation/widgets/settings_group.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, this.embedded = false});

  final bool embedded;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  PackageInfo _packageInfo = PackageInfo(
    appName: 'Meloplay',
    packageName: 'com.sy.meloplay',
    version: '1.0.0',
    buildNumber: '1',
  );
  bool _ignoringBatteryOptimizations = false;
  bool _isCheckingUpdates = false;
  bool _isExportingBackup = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadPackageInfo();
    unawaited(_loadBatteryOptimizationStatus());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadBatteryOptimizationStatus());
    }
  }

  Future<void> _loadBatteryOptimizationStatus() async {
    if (!Platform.isAndroid) return;
    try {
      final granted = await Permission.ignoreBatteryOptimizations.isGranted;
      if (mounted) {
        setState(() => _ignoringBatteryOptimizations = granted);
      }
    } catch (_) {}
  }

  Future<void> _requestBackgroundPlayback() async {
    if (!Platform.isAndroid) return;
    try {
      if (_ignoringBatteryOptimizations) {
        await openAppSettings();
      } else {
        final status = await Permission.ignoreBatteryOptimizations.request();
        if (mounted) {
          setState(() => _ignoringBatteryOptimizations = status.isGranted);
        }
      }
    } catch (_) {
      await openAppSettings();
    }
  }

  Future<void> _showErrorLogsSheet() {
    final l10n = AppLocalizations.of(context);
    return showAppBottomSheet<void>(
      context: context,
      title: l10n.tr('errorLogs'),
      subtitle: l10n.tr('errorLogsSub'),
      builder: (_) => const ErrorLogsSheetContent(),
    );
  }

  Future<void> _loadPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() => _packageInfo = info);
    }
  }

  Future<void> _launchUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw Exception('Cannot launch');
      }
    } catch (_) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('couldNotOpenLink'),
          isError: true,
        );
      }
    }
  }

  Future<void> _checkForUpdates() async {
    if (_isCheckingUpdates) return;
    setState(() => _isCheckingUpdates = true);
    final l10n = AppLocalizations.of(context);
    try {
      final info = await UpdateCheckService().checkForUpdate(
        throwOnError: true,
      );
      if (!mounted) return;
      if (info != null) {
        await showAppUpdateSheet(context, info);
      } else {
        AppSnackBar.show(context, l10n.tr('upToDate'));
      }
    } catch (_) {
      if (mounted) {
        AppSnackBar.show(context, l10n.tr('updateCheckFailed'), isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _isCheckingUpdates = false);
      }
    }
  }

  Future<void> _reportBug() async {
    var deviceDetails = 'Unknown device';
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final android = await DeviceInfoPlugin().androidInfo;
        deviceDetails =
            '${android.manufacturer} ${android.model} (Android ${android.version.release}, SDK ${android.version.sdkInt})';
      } catch (_) {}
    }

    final body =
        '### Describe the bug\n\n\n'
        '### Steps to reproduce\n1. \n2. \n\n'
        '### Environment\n'
        '- App Version: ${_packageInfo.version} (${_packageInfo.buildNumber})\n'
        '- Device: $deviceDetails\n';

    final uri = Uri.https('github.com', '/incrediblesy/Meloplay/issues/new', {
      'labels': 'bug',
      'body': body,
    });
    await _launchUrl(uri.toString());
  }

  Future<void> _shareApp() async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text:
              'Check out Meloplay Music Player!\nhttps://github.com/incrediblesy/Meloplay/releases',
          subject: 'Meloplay Music Player',
        ),
      );
    } catch (_) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('couldNotShareApp'),
          isError: true,
        );
      }
    }
  }

  Future<void> _exportBackup() async {
    if (_isExportingBackup) return;
    setState(() => _isExportingBackup = true);
    try {
      final file = await BackupService().writeBackupTempFile();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'meloplay_backup.json',
        ),
      );
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          '${AppLocalizations.of(context).tr('backupExportFailed')}: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExportingBackup = false);
      }
    }
  }

  Future<void> _showRestoreBackupSheet() {
    final l10n = AppLocalizations.of(context);
    return showAppBottomSheet<void>(
      context: context,
      title: l10n.tr('restoreBackup'),
      subtitle: l10n.tr('restoreBackupSub'),
      builder: (_) => RestoreBackupSheetContent(parentContext: context),
    );
  }

  Future<void> _showLanguageSheet() {
    final l10n = AppLocalizations.of(context);
    final currentLocale = context.read<LocaleCubit>().state;
    final currentCode = currentLocale?.languageCode;

    return showAppBottomSheet<void>(
      context: context,
      title: l10n.tr('language'),
      builder: (sheetContext) {
        final colorScheme = Theme.of(sheetContext).colorScheme;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LanguageTile(
              label: l10n.tr('languageSystem'),
              selected: currentCode == null,
              colorScheme: colorScheme,
              onTap: () {
                context.read<LocaleCubit>().setLocale(null);
                Navigator.of(sheetContext).pop();
              },
            ),
            for (final entry in AppLocalizations.languageNames.entries)
              LanguageTile(
                label: entry.value,
                selected: currentCode == entry.key,
                colorScheme: colorScheme,
                onTap: () {
                  context.read<LocaleCubit>().setLocale(Locale(entry.key));
                  Navigator.of(sheetContext).pop();
                },
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final currentLangCode = context.watch<LocaleCubit>().state?.languageCode;
    final currentLangLabel = currentLangCode == null
        ? l10n.tr('languageSystem')
        : (AppLocalizations.languageNames[currentLangCode] ?? currentLangCode);

    final list = ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, widget.embedded ? 8 : 8, 16, 28),
      children: [
        if (widget.embedded) ...[
          Text(
            l10n.tr('settings'),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 10),
        ],
        DeveloperCard(
          name: 'Shokh',
          subtitle: 'Software Engineer',
          followLabel: l10n.tr('follow'),
          starLabel: l10n.tr('starRepo'),
          onFollow: () => _launchUrl('https://github.com/incrediblesy'),
          onStarRepo: () =>
              _launchUrl('https://github.com/incrediblesy/Meloplay'),
        ),
        const SizedBox(height: 18),
        SettingsGroup(
          title: l10n.tr('playback'),
          children: [
            SettingsRow(
              icon: Icons.equalizer_rounded,
              title: l10n.tr('audioEqualizer'),
              subtitle: l10n.tr('audioEqualizerSub'),
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRouter.equalizerRoute),
            ),
            SettingsRow(
              icon: Icons.bedtime_rounded,
              title: l10n.tr('sleepTimer'),
              subtitle: l10n.tr('sleepTimerSub'),
              onTap: () => showSleepTimerSheet(context),
            ),
            if (Platform.isAndroid)
              SettingsRow(
                icon: Icons.battery_saver_rounded,
                title: l10n.tr('backgroundPlayback'),
                subtitle: _ignoringBatteryOptimizations
                    ? l10n.tr('backgroundPlaybackAllowed')
                    : l10n.tr('backgroundPlaybackSub'),
                onTap: _requestBackgroundPlayback,
              ),
          ],
        ),
        const SizedBox(height: 18),
        SettingsGroup(
          title: l10n.tr('appearanceAndLibrary'),
          children: [
            SettingsRow(
              icon: Icons.palette_rounded,
              title: l10n.tr('themes'),
              subtitle: l10n.tr('themesSub'),
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRouter.themesRoute),
            ),
            SettingsRow(
              icon: Icons.translate_rounded,
              title: l10n.tr('language'),
              subtitle: currentLangLabel,
              onTap: _showLanguageSheet,
            ),
            SettingsRow(
              icon: Icons.radar_rounded,
              title: l10n.tr('scanAndFilters'),
              subtitle: l10n.tr('scanAndFiltersSub'),
              onTap: () => Navigator.of(context).pushNamed(AppRouter.scanRoute),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SettingsGroup(
          title: l10n.tr('backupAndData'),
          children: [
            SettingsRow(
              icon: Icons.cloud_upload_outlined,
              title: l10n.tr('exportBackup'),
              subtitle: l10n.tr('exportBackupSub'),
              onTap: _exportBackup,
            ),
            SettingsRow(
              icon: Icons.cloud_download_outlined,
              title: l10n.tr('restoreBackup'),
              subtitle: l10n.tr('restoreBackupSub'),
              onTap: _showRestoreBackupSheet,
            ),
            SettingsRow(
              icon: Icons.article_outlined,
              title: l10n.tr('errorLogs'),
              subtitle: l10n.tr('errorLogsSub'),
              onTap: _showErrorLogsSheet,
            ),
          ],
        ),
        const SizedBox(height: 18),
        SettingsGroup(
          title: l10n.tr('about'),
          children: [
            SettingsRow(
              icon: Icons.share_rounded,
              title: l10n.tr('shareMeloplay'),
              subtitle: l10n.tr('shareMeloplaySub'),
              onTap: _shareApp,
            ),
            SettingsRow(
              icon: Icons.code_rounded,
              title: l10n.tr('sourceCode'),
              subtitle: 'github.com/incrediblesy/Meloplay',
              onTap: () => _launchUrl('https://github.com/incrediblesy/Meloplay'),
            ),
            SettingsRow(
              icon: Icons.bug_report_outlined,
              title: l10n.tr('reportBug'),
              subtitle: l10n.tr('reportBugSub'),
              onTap: _reportBug,
            ),
            SettingsRow(
              icon: Icons.description_outlined,
              title: l10n.tr('licenses'),
              subtitle: l10n.tr('licensesSub'),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'Meloplay',
                applicationVersion: _packageInfo.version,
              ),
            ),
            SettingsRow(
              icon: Icons.system_update_rounded,
              title: l10n.tr('checkForUpdates'),
              subtitle: _isCheckingUpdates
                  ? l10n.tr('checkingForUpdates')
                  : l10n.tr('checkForUpdatesSub'),
              onTap: _isCheckingUpdates ? null : _checkForUpdates,
            ),
            SettingsRow(
              icon: Icons.info_outline_rounded,
              title: l10n.tr('version'),
              subtitle: '${_packageInfo.version} (${_packageInfo.buildNumber})',
              showChevron: false,
            ),
          ],
        ),
      ],
    );

    if (widget.embedded) {
      return list;
    }

    return ThemedScaffold(title: l10n.tr('settings'), body: list);
  }
}
