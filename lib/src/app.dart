import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/current_song_scope.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';
import 'package:meloplay/src/core/theme/app_theme_data.dart';
import 'package:meloplay/src/features/config/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  ColorScheme? _lightDynamic;
  ColorScheme? _darkDynamic;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshDynamicPalette());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshDynamicPalette());
      try {
        context.read<PlayerBloc>().add(const PlayerSyncState());
      } catch (_) {}
    }
  }

  Future<void> _refreshDynamicPalette() async {
    try {
      final palette = await DynamicColorPlugin.getCorePalette();
      if (!mounted) return;
      final nextLight = palette?.toColorScheme(brightness: Brightness.light);
      final nextDark = palette?.toColorScheme(brightness: Brightness.dark);
      if (nextLight?.primary != _lightDynamic?.primary ||
          nextDark?.primary != _darkDynamic?.primary) {
        setState(() {
          _lightDynamic = nextLight;
          _darkDynamic = nextDark;
        });
      }
    } on PlatformException {
      // Dynamic color not supported on this platform/Android version.
    } on MissingPluginException {
      // Headless/unit test environment.
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LocaleCubit, Locale?>(
      builder: (context, locale) {
        return BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) {
            final accent = AppAccents.byName(state.accentName);
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'Meloplay',
              locale: locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                AppLocalizations.fallbackCupertinoDelegate,
              ],
              themeMode: state.themeMode,
              theme: AppThemeData.build(
                accent: accent,
                brightness: Brightness.light,
                dynamicColorScheme: state.useDynamicColor
                    ? _lightDynamic
                    : null,
              ),
              darkTheme: AppThemeData.build(
                accent: accent,
                brightness: Brightness.dark,
                amoledBlack: state.amoledBlack,
                dynamicColorScheme: state.useDynamicColor ? _darkDynamic : null,
              ),
              builder: (context, child) {
                return BlocSelector<PlayerBloc, PlayerState, String?>(
                  selector: (playerState) => playerState.currentSong?.id,
                  builder: (context, currentSongId) {
                    return CurrentSongScope(
                      currentSongId: currentSongId,
                      child: child ?? const SizedBox.shrink(),
                    );
                  },
                );
              },
              onGenerateRoute: AppRouter.generateRoute,
            );
          },
        );
      },
    );
  }
}
