import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/design_system/widgets/app_segmented_button.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/features/settings/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/language_tile.dart';

import 'package:meloplay/src/features/appearance/presentation/widgets/app_icon_picker.dart';

String replayGainLabel(AppLocalizations l10n, ReplayGainMode mode) {
  return switch (mode) {
    ReplayGainMode.off => l10n.tr('replayGainOff'),
    ReplayGainMode.track => l10n.tr('replayGainTrack'),
    ReplayGainMode.album => l10n.tr('replayGainAlbum'),
  };
}

String onlineLyricsPolicyLabel(
  AppLocalizations l10n,
  OnlineLyricsPolicy policy,
) {
  return switch (policy) {
    OnlineLyricsPolicy.off => l10n.tr('onlineLyricsOff'),
    OnlineLyricsPolicy.manual => l10n.tr('onlineLyricsManual'),
    OnlineLyricsPolicy.automatic => l10n.tr('onlineLyricsAutomatic'),
  };
}

String densityLevelLabel(AppLocalizations l10n, DensityLevel level) {
  return switch (level) {
    DensityLevel.compact => l10n.tr('densityCompact'),
    DensityLevel.comfortable => l10n.tr('densityComfortable'),
    DensityLevel.spacious => l10n.tr('densitySpacious'),
  };
}

String playerStyleLabel(AppLocalizations l10n, PlayerStyle style) {
  return switch (style) {
    PlayerStyle.classic => l10n.tr('playerStyleClassic'),
    PlayerStyle.immersive => l10n.tr('playerStyleImmersive'),
    PlayerStyle.minimal => l10n.tr('playerLayoutMinimal'),
    PlayerStyle.vinyl => l10n.tr('playerStyleVinyl'),
  };
}

String themeModeLabel(AppLocalizations l10n, ThemeMode mode) {
  return switch (mode) {
    ThemeMode.system => l10n.tr('system'),
    ThemeMode.light => l10n.tr('light'),
    ThemeMode.dark => l10n.tr('dark'),
  };
}

Future<void> showReplayGainSheet(
  BuildContext context, {
  required ReplayGainMode currentMode,
  required VoidCallback onChanged,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('replayGain'),
    subtitle: l10n.tr('replayGainSub'),
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final mode in ReplayGainMode.values)
            LanguageTile(
              label: replayGainLabel(l10n, mode),
              selected: currentMode == mode,
              colorScheme: colorScheme,
              onTap: () async {
                if (sl.isRegistered<MusicPlayer>()) {
                  await sl<MusicPlayer>().setReplayGainMode(mode);
                }
                onChanged();
                if (sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                }
              },
            ),
        ],
      );
    },
  );
}

Future<void> showInterfaceMotionSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final themeBloc = context.read<ThemeBloc>();
  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('interfaceAndMotion'),
    builder: (sheetContext) {
      return BlocBuilder<ThemeBloc, ThemeState>(
        bloc: themeBloc,
        builder: (context, s) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                child: SegmentedButton<DensityLevel>(
                  showSelectedIcon: false,
                  style: appSegmentedButtonStyle(context),
                  segments: [
                    ButtonSegment(
                      value: DensityLevel.compact,
                      label: Text(
                        l10n.tr('densityCompact'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment(
                      value: DensityLevel.comfortable,
                      label: Text(
                        l10n.tr('densityComfortable'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment(
                      value: DensityLevel.spacious,
                      label: Text(
                        l10n.tr('densitySpacious'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  selected: {s.densityLevel},
                  onSelectionChanged: (sel) =>
                      themeBloc.add(ChangeDensityLevel(sel.first)),
                ),
              ),
              SwitchListTile(
                dense: true,
                value: s.reducedMotion,
                onChanged: (v) => themeBloc.add(ToggleReducedMotion(v)),
                title: Text(l10n.tr('reducedMotion')),
                subtitle: Text(l10n.tr('reducedMotionSub')),
              ),
            ],
          );
        },
      );
    },
  );
}

Future<void> showStartupScreenSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final themeBloc = context.read<ThemeBloc>();
  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('startupScreen'),
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;
      final current = themeBloc.state.startupDestination;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LanguageTile(
            label: l10n.tr('library'),
            selected: current != 'home',
            colorScheme: colorScheme,
            onTap: () {
              themeBloc.add(ChangeStartupDestination('library'));
              Navigator.of(sheetContext).pop();
            },
          ),
          LanguageTile(
            label: l10n.tr('home'),
            selected: current == 'home',
            colorScheme: colorScheme,
            onTap: () {
              themeBloc.add(ChangeStartupDestination('home'));
              Navigator.of(sheetContext).pop();
            },
          ),
        ],
      );
    },
  );
}

Future<void> showOnlineLyricsPolicySheet(
  BuildContext context, {
  required OnlineLyricsPolicy current,
  required VoidCallback onChanged,
}) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('onlineLyrics'),
    subtitle: l10n.tr('onlineLyricsPrivacyNote'),
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final policy in OnlineLyricsPolicy.values)
            LanguageTile(
              label: onlineLyricsPolicyLabel(l10n, policy),
              selected: current == policy,
              colorScheme: colorScheme,
              onTap: () async {
                if (sl.isRegistered<AppStorage>()) {
                  await sl<AppStorage>().setValue(
                    HiveBox.onlineLyricsPolicyKey,
                    policy.name,
                  );
                }
                onChanged();
                if (sheetContext.mounted) {
                  Navigator.of(sheetContext).pop();
                }
              },
            ),
        ],
      );
    },
  );
}

Future<void> showLanguageSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  final currentCode = context.read<LocaleCubit>().state?.languageCode;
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

Future<void> showAppIconSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('appIcon'),
    builder: (_) => const Padding(
      padding: EdgeInsets.symmetric(vertical: 4),
      child: AppIconPicker(),
    ),
  );
}
