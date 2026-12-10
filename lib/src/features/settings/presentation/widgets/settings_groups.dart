import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_group.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_content.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/settings_sheets.dart';
import 'package:meloplay/src/features/home/presentation/widgets/customize_home_sheet.dart';
import 'package:meloplay/src/features/home/bloc/home_dashboard/home_dashboard_state.dart';
import 'package:meloplay/src/features/library/presentation/widgets/library_tabs_sheet.dart';

class SettingsGroups {
  const SettingsGroups({
    required this.requestBackgroundPlayback,
    required this.exportBackup,
    required this.showRestore,
    required this.checkForUpdates,
    required this.reportBug,
    required this.showErrorLogs,
    required this.shareApp,
    required this.refresh,
    required this.ignoringBatteryOptimizations,
    required this.isCheckingUpdates,
    required this.version,
  });

  final VoidCallback requestBackgroundPlayback;
  final VoidCallback exportBackup;
  final VoidCallback showRestore;
  final VoidCallback checkForUpdates;
  final VoidCallback reportBug;
  final VoidCallback showErrorLogs;
  final VoidCallback shareApp;
  final VoidCallback refresh;
  final bool ignoringBatteryOptimizations;
  final bool isCheckingUpdates;
  final String version;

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

  List<SettingsGroupData> build(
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
            onTap: () => showCustomizeHomeSheet(context, onChanged: refresh),
          ),
          SettingsRow(
            icon: Icons.view_column_outlined,
            title: l10n.tr('libraryTabsCustomize'),
            value: '$visibleLibraryTabs/${defaultLibraryTabOrder.length}',
            onTap: () =>
                showCustomizeLibraryTabsSheet(context, onChanged: refresh),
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
              onChanged: refresh,
            ),
          ),
          if (Platform.isAndroid)
            SettingsRow(
              icon: Icons.battery_saver_rounded,
              title: l10n.tr('backgroundPlayback'),
              subtitle: ignoringBatteryOptimizations
                  ? l10n.tr('backgroundPlaybackAllowed')
                  : l10n.tr('backgroundPlaybackSub'),
              onTap: requestBackgroundPlayback,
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
            onTap: exportBackup,
          ),
          SettingsRow(
            icon: Icons.cloud_download_outlined,
            title: l10n.tr('restoreBackup'),
            subtitle: l10n.tr('restoreBackupSub'),
            onTap: showRestore,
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
              onChanged: refresh,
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
                if (context.mounted) refresh();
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
            subtitle: isCheckingUpdates
                ? l10n.tr('checkingForUpdates')
                : l10n.tr('checkForUpdatesSub'),
            value: 'v$version',
            onTap: isCheckingUpdates ? null : checkForUpdates,
          ),
          SettingsRow(
            icon: Icons.bug_report_outlined,
            title: l10n.tr('reportBug'),
            subtitle: l10n.tr('reportBugSub'),
            onTap: reportBug,
          ),
          SettingsRow(
            icon: Icons.article_outlined,
            title: l10n.tr('errorLogs'),
            subtitle: l10n.tr('errorLogsSub'),
            onTap: showErrorLogs,
          ),
          SettingsRow(
            icon: Icons.share_rounded,
            title: l10n.tr('shareMeloplay'),
            subtitle: l10n.tr('shareMeloplaySub'),
            onTap: shareApp,
          ),
          SettingsRow(
            icon: Icons.description_outlined,
            title: l10n.tr('licenses'),
            subtitle: l10n.tr('licensesSub'),
            onTap: () => showLicensePage(
              context: context,
              applicationName: 'Meloplay',
              applicationVersion: version,
            ),
          ),
        ],
      ),
    ];
  }
}
