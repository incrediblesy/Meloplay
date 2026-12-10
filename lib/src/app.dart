import 'dart:async';

import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/storage/startup_storage_recovery.dart';
import 'package:meloplay/src/core/services/error_logger.dart';
import 'package:meloplay/src/core/shared/player/current_song_scope.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';
import 'package:meloplay/src/core/theme/app_theme_data.dart';
import 'package:meloplay/src/features/config/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/home/bloc/permission/permission_cubit.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class MyApp extends StatefulWidget {
  const MyApp({required this.storageRecovery, super.key});

  final StartupStorageRecovery storageRecovery;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  ColorScheme? _lightDynamic;
  ColorScheme? _darkDynamic;
  int? _lastArtworkSongId;

  void _syncArtworkAccent(String? songIdRaw) {
    final songId = songIdRaw != null ? int.tryParse(songIdRaw) : null;
    if (songId == null || songId == _lastArtworkSongId) return;
    _lastArtworkSongId = songId;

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
                      return AnimatedBuilder(
                        animation: widget.storageRecovery,
                        builder: (context, _) {
                          if (widget.storageRecovery.isRequired) {
                            return _StorageRecoveryRequiredScreen(
                              recovery: widget.storageRecovery,
                            );
                          }
                          return CurrentSongScope(
                            currentSongId: currentSongId,
                            child: motionChild,
                          );
                        },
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

class _StorageRecoveryRequiredScreen extends StatelessWidget {
  const _StorageRecoveryRequiredScreen({required this.recovery});

  final StartupStorageRecovery recovery;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Material(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.tr('storageRecoveryRequired'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: recovery.isRetrying
                    ? null
                    : () => recovery.retry().catchError((Object error) {
                        unawaited(
                          ErrorLogger.instance.recordError(
                            error,
                            StackTrace.current,
                            context: 'StartupStorageRecoveryRetry',
                          ),
                        );
                      }),
                child: recovery.isRetrying
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.tr('retry')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
