import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/app/navigation/player_sheet_controller.dart';
import 'package:meloplay/src/shared/presentation/player/current_song_scope.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/app_theme_data.dart';
import 'package:meloplay/src/features/settings/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/library/bloc/permission/permission_cubit.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  ColorScheme? _lightDynamic;
  ColorScheme? _darkDynamic;
  int? _lastArtworkSongId;
  final PlayerSheetController _playerSheetController = PlayerSheetController();

  void _syncArtworkAccent(String? songIdRaw) {
    final songId = songIdRaw != null ? int.tryParse(songIdRaw) : null;
    if (songId == null || songId == _lastArtworkSongId) return;
    _lastArtworkSongId = songId;
    _prewarmPlayerArtwork(songId);

    final cached = ArtworkColorExtractor.peek(songId);
    if (cached != null) {
      context.read<ThemeBloc>().add(UpdateArtworkColor(cached));
      return;
    }

    unawaited(
      ArtworkColorExtractor.extractForSong(songId).then((color) {
        if (!mounted || _lastArtworkSongId != songId) return;
        context.read<ThemeBloc>().add(UpdateArtworkColor(color));
      }),
    );
  }

  /// Pre-fetches the full-size artwork the expandable player sheet paints so
  /// the first tap-open never blocks on a MediaStore query. The bytes re-enter
  /// the bounded [ArtworkMemoryCache], so this costs one lookup per track.
  void _prewarmPlayerArtwork(int songId) {
    unawaited(
      ArtworkMemoryCache.load(id: songId, type: ArtworkKind.audio, size: 900),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshDynamicPalette());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _playerSheetController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshDynamicPalette());
      try {
        context.read<PlayerBloc>().add(const PlayerSyncState());
      } catch (_) {}
      try {
        final permCubit = context.read<PermissionCubit>();
        if (permCubit.state.status == MediaPermissionStatus.denied) {
          unawaited(permCubit.checkAndRequest());
        }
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

            return BlocListener<PlayerBloc, PlayerState>(
              listenWhen: (prev, curr) =>
                  prev.currentSong?.id != curr.currentSong?.id,
              listener: (context, playerState) {
                if (state.useArtworkColor) {
                  _syncArtworkAccent(playerState.currentSong?.id);
                }
              },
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
                      if (!state.useArtworkColor) {
                        _lastArtworkSongId = null;
                      } else if (currentSongId != null) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _syncArtworkAccent(currentSongId);
                        });
                      }
                      return PlayerSheetScope(
                        controller: _playerSheetController,
                        child: CurrentSongScope(
                          currentSongId: currentSongId,
                          child: motionChild,
                        ),
                      );
                    },
                  );
                },
                onGenerateRoute: AppRouter.generateRoute,
              ),
            );
          },
        );
      },
    );
  }
}
