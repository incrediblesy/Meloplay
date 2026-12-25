import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/shared/presentation/player/current_song_scope.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/app_theme_data.dart';
import 'package:meloplay/src/features/settings/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/library/bloc/permission/permission_cubit.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/app/di/presentation_service_resolver.dart';
import 'package:meloplay/src/shared/presentation/utils/optional_provider.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  ColorScheme? _lightDynamic;
  ColorScheme? _darkDynamic;
  int? _lastArtworkSongId;
  int _artworkRequest = 0;

  void _syncArtworkAccent(String? songIdRaw) {
    final songId = songIdRaw != null ? int.tryParse(songIdRaw) : null;
    if (songId == _lastArtworkSongId) return;
    _lastArtworkSongId = songId;
    final request = ++_artworkRequest;
    if (songId == null) {
      context.read<ThemeBloc>().add(UpdateArtworkColor(null));
      return;
    }

    final cached = ArtworkColorExtractor.peek(songId);
    if (cached != null) {
      context.read<ThemeBloc>().add(UpdateArtworkColor(cached));
      return;
    }

    unawaited(
      ArtworkColorExtractor.extractForSong(songId).then((color) {
        if (!mounted || _artworkRequest != request) return;
        context.read<ThemeBloc>().add(UpdateArtworkColor(color));
      }),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (context.read<ThemeBloc>().state.useArtworkColor) {
      _syncArtworkAccent(context.read<PlayerBloc>().state.currentSong?.id);
    }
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
      maybeRead<PlayerBloc>(context)?.add(const PlayerSyncState());
      final permCubit = maybeRead<PermissionCubit>(context);
      if (permCubit?.state.status == MediaPermissionStatus.denied) {
        unawaited(permCubit!.checkAndRequest());
      }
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
            final baseAccent = state.customSeedColorValue != null
                ? AppAccent(
                    name: 'Custom',
                    seedColor: Color(state.customSeedColorValue!),
                  )
                : AppAccents.byName(state.accentName);
            final effectiveAccent =
                state.useArtworkColor && state.artworkSeedColor != null
                ? AppAccent(name: 'Artwork', seedColor: state.artworkSeedColor!)
                : baseAccent;

            return MultiBlocListener(
              listeners: [
                BlocListener<ThemeBloc, ThemeState>(
                  listenWhen: (previous, current) =>
                      previous.useArtworkColor != current.useArtworkColor,
                  listener: (context, theme) {
                    _lastArtworkSongId = null;
                    _artworkRequest++;
                    if (theme.useArtworkColor) {
                      _syncArtworkAccent(
                        context.read<PlayerBloc>().state.currentSong?.id,
                      );
                    }
                  },
                ),
                BlocListener<PlayerBloc, PlayerState>(
                  listenWhen: (prev, curr) =>
                      prev.currentSong?.id != curr.currentSong?.id,
                  listener: (context, playerState) {
                    if (context.read<ThemeBloc>().state.useArtworkColor) {
                      _syncArtworkAccent(playerState.currentSong?.id);
                    }
                  },
                ),
              ],
              child: AppScope(
                resolve: resolvePresentationService,
                child: MaterialApp(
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
                  themeAnimationDuration: state.reducedMotion
                      ? Duration.zero
                      : AppMotion.fast,
                  theme: AppThemeData.build(
                    accent: effectiveAccent,
                    brightness: Brightness.light,
                    compactDensity: state.compactDensity,
                    dynamicColorScheme: state.useDynamicColor
                        ? _lightDynamic
                        : null,
                  ),
                  darkTheme: AppThemeData.build(
                    accent: effectiveAccent,
                    brightness: Brightness.dark,
                    amoledBlack: state.amoledBlack,
                    compactDensity: state.compactDensity,
                    dynamicColorScheme: state.useDynamicColor
                        ? _darkDynamic
                        : null,
                  ),
                  builder: (context, child) {
                    final mq = MediaQuery.of(context);
                    final motionChild = state.reducedMotion
                        ? MediaQuery(
                            data: mq.copyWith(disableAnimations: true),
                            child: child ?? const SizedBox.shrink(),
                          )
                        : (child ?? const SizedBox.shrink());
                    return BlocSelector<PlayerBloc, PlayerState, String?>(
                      selector: (playerState) => playerState.currentSong?.id,
                      builder: (context, currentSongId) {
                        return CurrentSongScope(
                          currentSongId: currentSongId,
                          child: motionChild,
                        );
                      },
                    );
                  },
                  onGenerateRoute: AppRouter.generateRoute,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
