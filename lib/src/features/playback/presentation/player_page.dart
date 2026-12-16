import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_layout.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  Color? _ambientColor;
  String? _colorSongId;
  int _colorGeneration = 0;
  bool _showLyrics = false;
  double _dragDistance = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final item = context.read<PlayerBloc>().state.currentSong;
    if (item != null && item.id != _colorSongId) {
      _scheduleColor(item.id);
    }
  }

  void _scheduleColor(String id) {
    _colorSongId = id;
    final generation = ++_colorGeneration;
    final songId = int.tryParse(id);
    // Resolve after the current frame so state changes never occur during build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _colorGeneration) return;
      unawaited(_resolveColor(songId, generation));
    });
  }

  Future<void> _resolveColor(int? songId, int generation) async {
    Color? color;
    try {
      if (songId != null) {
        color =
            ArtworkColorExtractor.peek(songId) ??
            await ArtworkColorExtractor.extractForSong(songId);
      }
    } catch (_) {
      color = null;
    }
    if (!mounted || generation != _colorGeneration) return;
    if (color != _ambientColor) setState(() => _ambientColor = color);
  }

  SongModel? _songFor(PlayerState state, MediaItem item) {
    for (final song in state.playlist) {
      if (song.id.toString() == item.id) return song;
    }
    return null;
  }

  void _dragStart(DragStartDetails _) => _dragDistance = 0;

  void _dragUpdate(DragUpdateDetails details) {
    _dragDistance += details.primaryDelta ?? 0;
  }

  void _dragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_dragDistance > 64 || velocity > 450) {
      Navigator.of(context).maybePop();
    }
    _dragDistance = 0;
  }

  @override
  Widget build(BuildContext context) {
    final preferences = context
        .select<
          ThemeBloc?,
          ({bool solid, PlayerStyle style, double intensity})
        >(
          (bloc) => (
            solid: bloc?.state.playerBackgroundSolid ?? false,
            style: bloc?.state.playerStyle ?? PlayerStyle.classic,
            intensity: bloc?.state.playerBackgroundIntensity ?? 0.7,
          ),
        );
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = Theme.of(context).scaffoldBackgroundColor;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return PopScope(
      canPop: !_showLyrics,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _showLyrics) setState(() => _showLyrics = false);
      },
      child: Scaffold(
        backgroundColor:
            preferences.style == PlayerStyle.immersive &&
                !preferences.solid &&
                !ThemeColors.isAmoled(context)
            ? const Color(0xFF101014)
            : base,
        body: BlocListener<PlayerBloc, PlayerState>(
          listenWhen: (previous, current) =>
              previous.currentSong?.id != current.currentSong?.id ||
              (previous.currentSong != null &&
                  current.currentSong == null &&
                  current.playlist.isEmpty),
          listener: (context, state) {
            if (state.currentSong == null && state.playlist.isEmpty) {
              final route = ModalRoute.of(context);
              final navigator = Navigator.of(context);
              if (route != null && route.isActive) {
                if (route.isCurrent) {
                  navigator.pop();
                } else {
                  navigator.removeRoute(route);
                }
              }
              return;
            }
            final id = state.currentSong?.id;
            if (id != null) _scheduleColor(id);
          },
          child: BlocSelector<PlayerBloc, PlayerState, MediaItem?>(
            selector: (state) => state.currentSong,
            builder: (context, item) {
              final immersive = preferences.style == PlayerStyle.immersive;
              final tonal =
                  !preferences.solid &&
                  !ThemeColors.isAmoled(context) &&
                  preferences.style != PlayerStyle.minimal;
              final cinematic = immersive;
              final tintedImmersive = immersive && tonal;
              final colors = Theme.of(context).colorScheme;
              final surface = tintedImmersive
                  ? Color.alphaBlend(
                      (_ambientColor ?? colors.primary).withValues(
                        alpha: (preferences.intensity * 0.30).clamp(0.0, 0.45),
                      ),
                      const Color(0xFF101014),
                    )
                  : base;
              final localTheme = tintedImmersive
                  ? Theme.of(context).copyWith(
                      brightness: Brightness.dark,
                      scaffoldBackgroundColor: surface,
                      colorScheme: colors.copyWith(
                        brightness: Brightness.dark,
                        surface: surface,
                        onSurface: Colors.white,
                        onSurfaceVariant: Colors.white70,
                        primary: Colors.white,
                        onPrimary: Colors.black,
                        secondary: Colors.white70,
                        onSecondary: Colors.black,
                      ),
                      extensions: [
                        for (final extension in Theme.of(
                          context,
                        ).extensions.values)
                          if (extension is MeloplayThemeExtension)
                            extension.copyWith(
                              primaryColor: Colors.white,
                              secondaryColor: Colors.white70,
                              textColor: Colors.white,
                              iconColor: Colors.white,
                              surfaceSubtle: Colors.white.withValues(
                                alpha: 0.10,
                              ),
                              surfaceRaised: surface,
                              onSurfaceMuted: Colors.white70,
                            )
                          else
                            extension,
                      ],
                      textTheme: Theme.of(context).textTheme.apply(
                        bodyColor: Colors.white,
                        displayColor: Colors.white,
                      ),
                    )
                  : Theme.of(context);
              return Theme(
                data: localTheme,
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value:
                      (cinematic || dark
                              ? SystemUiOverlayStyle.light
                              : SystemUiOverlayStyle.dark)
                          .copyWith(
                            statusBarColor: cinematic
                                ? Colors.transparent
                                : null,
                            systemNavigationBarColor: surface,
                            systemNavigationBarDividerColor: surface,
                            systemNavigationBarIconBrightness:
                                tintedImmersive || dark
                                ? Brightness.light
                                : Brightness.dark,
                          ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimatedContainer(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 150),
                        curve: Curves.easeOut,
                        decoration: !cinematic && tonal && _ambientColor != null
                            ? BoxDecoration(
                                color: surface,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color.alphaBlend(
                                      _ambientColor!.withValues(
                                        alpha: (preferences.intensity * 0.42)
                                            .clamp(0.0, 0.6),
                                      ),
                                      base,
                                    ),
                                    base,
                                  ],
                                  stops: const [0, 0.82],
                                ),
                              )
                            : BoxDecoration(color: surface),
                      ),
                      SafeArea(
                        top: false,
                        child: item == null
                            ? const SizedBox.shrink()
                            : LayoutBuilder(
                                builder: (context, constraints) {
                                  final state = context
                                      .read<PlayerBloc>()
                                      .state;
                                  final landscape =
                                      constraints.maxWidth >
                                          constraints.maxHeight ||
                                      constraints.maxWidth > 680;
                                  return PlayerLayout(
                                    mediaItem: item,
                                    songModel: _songFor(state, item),
                                    screenHeight: constraints.maxHeight,
                                    isLandscape: landscape,
                                    style: preferences.style,
                                    showLyrics: _showLyrics,
                                    overArtwork: cinematic && !_showLyrics,
                                    immersiveArtwork: cinematic && !landscape,
                                    immersiveSurface: surface,
                                    onToggleLyrics: () => setState(
                                      () => _showLyrics = !_showLyrics,
                                    ),
                                    onDragStart: _dragStart,
                                    onDragUpdate: _dragUpdate,
                                    onDragEnd: _dragEnd,
                                    onDragCancel: () => _dragDistance = 0,
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
