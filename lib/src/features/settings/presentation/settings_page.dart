import 'dart:async';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/updates/update_check_service.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/shared/presentation/sheets/app_update_sheet.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/settings/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/developer_card.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/error_logs_sheet.dart';
import 'package:meloplay/src/features/backup/presentation/restore_backup_sheet.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_group.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_sheets.dart';
import 'package:meloplay/src/features/home/presentation/widgets/customize_home_sheet.dart';
import 'package:meloplay/src/features/home/bloc/home_dashboard/home_dashboard_state.dart';
import 'package:meloplay/src/features/library/presentation/widgets/library_tabs_sheet.dart';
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
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadPackageInfo());
    unawaited(_loadBatteryOptimizationStatus());
  }

  @override
  void dispose() {
    _searchController.dispose();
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

  Future<void> _loadPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    if (mounted) setState(() => _packageInfo = info);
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
          text: 'Check out Meloplay Music Player!\nhttps://github.com/incrediblesy/Meloplay/releases',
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
      final backupService = sl<BackupService>();
      final file = await backupService.writeBackupTempFile();
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: 'meloplay_backup.json'),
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

  ReplayGainMode get _currentReplayGainMode => sl.isRegistered<MusicPlayer>()
      ? sl<MusicPlayer>().replayGainMode
      : ReplayGainMode.off;

  OnlineLyricsPolicy get _onlineLyricsPolicy => sl.isRegistered<AppStorage>()
      ? parseOnlineLyricsPolicy(
          sl<AppStorage>().getNullable<String>(HiveBox.onlineLyricsPolicyKey),
        )
      : OnlineLyricsPolicy.manual;

  bool get _autoUpdateCheck => sl.isRegistered<AppStorage>()
      ? sl<AppStorage>().getValue<bool>(
          HiveBox.autoUpdateCheckKey,
          defaultValue: false,
        )
      : false;

  int _visibleHomeSectionsCount() {
    if (!sl.isRegistered<AppStorage>()) return defaultHomeSectionOrder.length;
    final rawHidden = sl<AppStorage>().getNullable<List<dynamic>>(
      HiveBox.homeHiddenSectionsKey,
    );
    final hiddenCount = rawHidden == null
        ? 0
        : rawHidden
              .map((e) => e.toString())
              .where(defaultHomeSectionOrder.contains)
              .toSet()
              .length;
    final visible = defaultHomeSectionOrder.length - hiddenCount;
    return visible > 0 ? visible : defaultHomeSectionOrder.length;
  }

  List<({String title, List<SettingsRow> rows})> _buildGroups(
    BuildContext context,
    AppLocalizations l10n,
    ThemeState themeState,
    String currentLangLabel,
  ) {
    final visibleHomeSections = _visibleHomeSectionsCount();
    final visibleLibraryTabs = resolveVisibleLibraryTabs(
      sl.isRegistered<AppStorage>() ? sl<AppStorage>() : null,
    ).length;

    return [
      (
        title: l10n.tr('appearance'),
        rows: [
          SettingsRow(
            icon: Icons.palette_rounded,
            title: l10n.tr('themes'),
            subtitle: l10n.tr('themesSub'),
            value: themeModeLabel(l10n, themeState.themeMode),
            searchKeywords: [
              l10n.tr('themeMode'),
              l10n.tr('amoledBlack'),
              l10n.tr('accentColor'),
              l10n.tr('followNowPlayingSub'),
              l10n.tr('visualStylePresets'),
              l10n.tr('presetAmoledMinimal'),
              l10n.tr('presetArtworkImmersive'),
              l10n.tr('presetMaterialExpressive'),
              l10n.tr('presetEditorial'),
              l10n.tr('resetToDefault'),
            ],
            onTap: () => Navigator.of(context).pushNamed(AppRouter.themesRoute),
          ),
          SettingsRow(
            icon: Icons.album_rounded,
            title: l10n.tr('playerAppearance'),
            value: playerStyleLabel(l10n, themeState.playerStyle),
            searchKeywords: [
              l10n.tr('playerStyleClassic'),
              l10n.tr('playerStyleImmersive'),
              l10n.tr('playerLayoutMinimal'),
              l10n.tr('playerStyleVinyl'),
              l10n.tr('solidPlayerBg'),
              l10n.tr('floatingMiniPlayer'),
              l10n.tr('showMiniPlayerQueue'),
            ],
            onTap: () =>
                Navigator.of(context)
                    .pushNamed(AppRouter.playerAppearanceRoute),
          ),
          SettingsRow(
            icon: Icons.apps_rounded,
            title: l10n.tr('appIcon'),
            onTap: () => showAppIconSheet(context),
          ),
          SettingsRow(
            icon: Icons.tune_rounded,
            title: l10n.tr('interfaceAndMotion'),
            value: densityLevelLabel(l10n, themeState.densityLevel),
            searchKeywords: [
              l10n.tr('densityCompact'),
              l10n.tr('densityComfortable'),
              l10n.tr('densitySpacious'),
              l10n.tr('compactDensity'),
              l10n.tr('reducedMotion'),
            ],
            onTap: () => showInterfaceMotionSheet(context),
          ),
          SettingsRow(
            icon: Icons.dashboard_customize_outlined,
            title: l10n.tr('homeCustomize'),
            value: '$visibleHomeSections/${defaultHomeSectionOrder.length}',
            onTap: () => showCustomizeHomeSheet(
              context,
              onChanged: () {
                if (mounted) setState(() {});
              },
            ),
          ),
          SettingsRow(
            icon: Icons.view_column_outlined,
            title: l10n.tr('libraryTabsCustomize'),
            value: '$visibleLibraryTabs/${defaultLibraryTabOrder.length}',
            onTap: () => showCustomizeLibraryTabsSheet(
              context,
              onChanged: () {
                if (mounted) setState(() {});
              },
            ),
          ),
          SettingsRow(
            icon: Icons.home_rounded,
            title: l10n.tr('startupScreen'),
            value: themeState.startupDestination == 'home'
                ? l10n.tr('home')
                : l10n.tr('library'),
            onTap: () => showStartupScreenSheet(context),
          ),
          SettingsRow(
            icon: Icons.translate_rounded,
            title: l10n.tr('language'),
            value: currentLangLabel,
            onTap: () => showLanguageSheet(context),
          ),
        ],
      ),
      (
        title: l10n.tr('playback'),
        rows: [
          SettingsRow(
            icon: Icons.equalizer_rounded,
            title: l10n.tr('audioEqualizer'),
            subtitle: l10n.tr('audioEqualizerSub'),
            searchKeywords: [l10n.tr('presets'), l10n.tr('equalizerReset')],
            onTap: () =>
                Navigator.of(context).pushNamed(AppRouter.equalizerRoute),
          ),
          SettingsRow(
            icon: Icons.graphic_eq_rounded,
            title: l10n.tr('replayGain'),
            subtitle: l10n.tr('replayGainSub'),
            value: replayGainLabel(l10n, _currentReplayGainMode),
            searchKeywords: [
              l10n.tr('replayGainTrack'),
              l10n.tr('replayGainAlbum'),
            ],
            onTap: () => showReplayGainSheet(
              context,
              currentMode: _currentReplayGainMode,
              onChanged: () {
                if (mounted) setState(() {});
              },
            ),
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
      (
        title: l10n.tr('library'),
        rows: [
          SettingsRow(
            icon: Icons.radar_rounded,
            title: l10n.tr('scanAndFilters'),
            subtitle: l10n.tr('scanAndFiltersSub'),
            onTap: () => Navigator.of(context).pushNamed(AppRouter.scanRoute),
          ),
          SettingsRow(
            icon: Icons.bar_chart_rounded,
            title: l10n.tr('listeningInsights'),
            subtitle: l10n.tr('listeningActivity'),
            onTap: () =>
                Navigator.of(context)
                    .pushNamed(AppRouter.listeningInsightsRoute),
          ),
        ],
      ),
      (
        title: l10n.tr('backupAndData'),
        rows: [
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
        ],
      ),
      (
        title: l10n.tr('privacyAndNetwork'),
        rows: [
          SettingsRow(
            icon: Icons.lyrics_outlined,
            title: l10n.tr('onlineLyrics'),
            value: onlineLyricsPolicyLabel(l10n, _onlineLyricsPolicy),
            onTap: () => showOnlineLyricsPolicySheet(
              context,
              current: _onlineLyricsPolicy,
              onChanged: () {
                if (mounted) setState(() {});
              },
            ),
          ),
          SettingsRow(
            icon: Icons.update_rounded,
            title: l10n.tr('autoUpdateCheck'),
            subtitle: l10n.tr('autoUpdateCheckSub'),
            showChevron: false,
            trailing: Switch(
              value: _autoUpdateCheck,
              onChanged: (value) async {
                if (sl.isRegistered<AppStorage>()) {
                  await sl<AppStorage>().setValue(
                    HiveBox.autoUpdateCheckKey,
                    value,
                  );
                }
                if (mounted) setState(() {});
              },
            ),
          ),
        ],
      ),
      (
        title: l10n.tr('about'),
        rows: [
          SettingsRow(
            icon: Icons.system_update_rounded,
            title: l10n.tr('checkForUpdates'),
            subtitle: _isCheckingUpdates
                ? l10n.tr('checkingForUpdates')
                : l10n.tr('checkForUpdatesSub'),
            value: 'v${_packageInfo.version}',
            onTap: _isCheckingUpdates ? null : _checkForUpdates,
          ),
          SettingsRow(
            icon: Icons.bug_report_outlined,
            title: l10n.tr('reportBug'),
            subtitle: l10n.tr('reportBugSub'),
            onTap: _reportBug,
          ),
          SettingsRow(
            icon: Icons.article_outlined,
            title: l10n.tr('errorLogs'),
            subtitle: l10n.tr('errorLogsSub'),
            onTap: _showErrorLogsSheet,
          ),
          SettingsRow(
            icon: Icons.share_rounded,
            title: l10n.tr('shareMeloplay'),
            subtitle: l10n.tr('shareMeloplaySub'),
            onTap: _shareApp,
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
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final currentLangCode = context.watch<LocaleCubit>().state?.languageCode;
    final currentLangLabel = currentLangCode == null
        ? l10n.tr('languageSystem')
        : (AppLocalizations.languageNames[currentLangCode] ?? currentLangCode);
    final themeState = context.watch<ThemeBloc>().state;

    final query = _searchQuery.trim().toLowerCase();
    bool matches(String groupTitle, SettingsRow row) {
      if (query.isEmpty) return true;
      return groupTitle.toLowerCase().contains(query) ||
          row.title.toLowerCase().contains(query) ||
          (row.subtitle?.toLowerCase().contains(query) ?? false) ||
          (row.value?.toLowerCase().contains(query) ?? false) ||
          row.searchKeywords.any((kw) => kw.toLowerCase().contains(query));
    }

    final groups = _buildGroups(context, l10n, themeState, currentLangLabel);
    final filteredGroups = [
      for (final group in groups)
        (
          title: group.title,
          rows: group.rows.where((r) => matches(group.title, r)).toList(),
        ),
    ].where((g) => g.rows.isNotEmpty).toList();

    final list = ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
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
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _searchQuery = value),
          decoration: InputDecoration(
            hintText: l10n.tr('searchSettingsHint'),
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: l10n.tr('clear'),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                  )
                : null,
            isDense: true,
            filled: true,
            fillColor: ThemeColors.surfaceSubtle(context),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < filteredGroups.length; i++) ...[
          if (i > 0) const SizedBox(height: 18),
          SettingsGroup(
            title: filteredGroups[i].title,
            children: filteredGroups[i].rows,
          ),
        ],
        if (filteredGroups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                Text(
                  l10n.tr('noMatchingSettings'),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: ThemeColors.onSurfaceMuted(context),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                  child: Text(l10n.tr('clearSearch')),
                ),
              ],
            ),
          ),
        if (query.isEmpty) ...[
          const SizedBox(height: 18),
          DeveloperCard(
            name: 'Shokh',
            subtitle: 'Software Engineer',
            followLabel: l10n.tr('follow'),
            starLabel: l10n.tr('starRepo'),
            onFollow: () => _launchUrl('https://github.com/incrediblesy'),
            onStarRepo: () =>
                _launchUrl('https://github.com/incrediblesy/Meloplay'),
          ),
        ],
      ],
    );

    if (widget.embedded) return list;
    return ThemedScaffold(title: l10n.tr('settings'), body: list);
  }
}
