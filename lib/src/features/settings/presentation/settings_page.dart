import 'dart:async';
import 'dart:io';

import 'package:meloplay/src/features/settings/presentation/widgets/settings_groups.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/core/updates/update_check_service.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/shared/presentation/sheets/app_update_sheet.dart';
import 'package:meloplay/src/features/settings/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/error_logs_sheet.dart';
import 'package:meloplay/src/app/widgets/sheets/restore_backup_sheet.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_content.dart';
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
    unawaited(_loadPackageInfo());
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
      if (mounted) setState(() => _ignoringBatteryOptimizations = granted);
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'BatteryOptimizationStatus',
        ),
      );
    }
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

  Future<void> _loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _packageInfo = info);
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: 'PackageInfo'),
      );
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
      if (mounted) setState(() => _isCheckingUpdates = false);
    }
  }

  Future<void> _reportBug() async {
    var deviceDetails = 'Unknown device';
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final android = await DeviceInfoPlugin().androidInfo;
        deviceDetails =
            '${android.manufacturer} ${android.model} (Android ${android.version.release}, SDK ${android.version.sdkInt})';
      } catch (error, stack) {
        unawaited(
          ErrorLogger.instance.recordError(
            error,
            stack,
            context: 'BugReportDeviceInfo',
          ),
        );
      }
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
      final l10n = AppLocalizations.of(context);
      await SharePlus.instance.share(
        ShareParams(
          text:
              '${l10n.tr('shareMeloplay')} — Meloplay\nhttps://github.com/incrediblesy/Meloplay/releases',
          subject: 'Meloplay',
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
      final backupService = AppScope.require<BackupService>(context);
      final file = await backupService.writeBackupTempFile();
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: 'meloplay_backup.json'),
      );
    } catch (error, stack) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('backupExportFailed'),
          isError: true,
        );
      }
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: 'ExportBackup'),
      );
    } finally {
      if (mounted) setState(() => _isExportingBackup = false);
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

  Future<void> _showErrorLogsSheet() {
    final l10n = AppLocalizations.of(context);
    return showAppBottomSheet<void>(
      context: context,
      title: l10n.tr('errorLogs'),
      subtitle: l10n.tr('errorLogsSub'),
      builder: (_) => const ErrorLogsSheetContent(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final currentLangCode = context.watch<LocaleCubit>().state?.languageCode;
    final currentLangLabel = currentLangCode == null
        ? l10n.tr('languageSystem')
        : (AppLocalizations.languageNames[currentLangCode] ?? currentLangCode);
    final themeState = context.watch<ThemeBloc>().state;

    final groups = SettingsGroups(
      requestBackgroundPlayback: _requestBackgroundPlayback,
      exportBackup: _exportBackup,
      showRestore: _showRestoreBackupSheet,
      checkForUpdates: _checkForUpdates,
      reportBug: _reportBug,
      showErrorLogs: _showErrorLogsSheet,
      shareApp: _shareApp,
      ignoringBatteryOptimizations: _ignoringBatteryOptimizations,
      isCheckingUpdates: _isCheckingUpdates,
      version: _packageInfo.version,
      refresh: () {
        if (mounted) setState(() {});
      },
    ).build(context, l10n, themeState, currentLangLabel);
    return SettingsContent(
      groups: groups,
      embedded: widget.embedded,
      onFollowDeveloper: () => _launchUrl('https://github.com/incrediblesy'),
      onStarRepository: () =>
          _launchUrl('https://github.com/incrediblesy/Meloplay'),
    );
  }
}
