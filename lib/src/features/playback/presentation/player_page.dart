import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/widgets/immersive_scaffold.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/lyrics/data/current_track_lyrics_cache.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/layouts/player_layout.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_lyrics_builder.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, this.lyricsBuilder});

  final PlayerLyricsBuilder? lyricsBuilder;

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  Color? _ambientColor;
  String? _colorSongId;
  int _colorGeneration = 0;
  bool _showLyrics = false;
  double _dragDistance = 0;
  final _lyricsCache = CurrentTrackLyricsCache();

  @override
  void dispose() {
    _lyricsCache.clear();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final item = context.read<PlayerBloc>().state.currentSong;
    _syncColor(item?.id, context.watch<ThemeBloc?>()?.state);
  }

  void _syncColor(String? id, ThemeState? preferences) {
    if (preferences?.playerBackgroundSolid == true ||
        preferences?.playerStyle == PlayerStyle.minimal ||
        preferences?.playerBackgroundIntensity == 0 ||
        ThemeColors.isAmoled(context)) {
      id = null;
    }
    if (_colorSongId == id) return;
    _colorSongId = id;
    final generation = ++_colorGeneration;
    final songId = id == null ? null : int.tryParse(id);
    _ambientColor = songId == null ? null : ArtworkColorExtractor.peek(songId);
    if (id == null) return;
    if (_ambientColor != null || songId == null) return;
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
    final index = state.currentIndex;
    if (index >= 0 &&
        index < state.playlist.length &&
        state.playlist[index].id.toString() == item.id) {
      return state.playlist[index];
    }
    SongModel? match;
    for (final song in state.playlist) {
      if (song.id.toString() != item.id) continue;
      if (match != null) return null;
      match = song;
    }
    return match;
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
      child: ImmersiveScaffold(
        backgroundColor:
            preferences.style == PlayerStyle.immersive &&
                !preferences.solid &&
                !ThemeColors.isAmoled(context)
            ? const Color(0xFF101014)
            : base,
        body: BlocListener<PlayerBloc, PlayerState>(
          listenWhen: (previous, current) =>
              previous.currentSong?.id != current.currentSong?.id ||
              (previous.playlist.isNotEmpty &&
                  current.currentSong == null &&
                  current.playlist.isEmpty),
          listener: (context, state) {
            _lyricsCache.clear();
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
            _syncColor(
              state.currentSong?.id,
              context.read<ThemeBloc?>()?.state,
            );
          },
          child: BlocBuilder<PlayerBloc, PlayerState>(
            buildWhen: (previous, current) =>
                previous.currentSong != current.currentSong ||
                previous.currentIndex != current.currentIndex ||
                !identical(previous.playlist, current.playlist),
            builder: (context, state) {
              final item = state.currentSong;
              final immersive = preferences.style == PlayerStyle.immersive;
              final tonal =
                  !preferences.solid &&
                  !ThemeColors.isAmoled(context) &&
                  preferences.intensity > 0 &&
                  preferences.style != PlayerStyle.minimal;
              final cinematic = immersive;
              final viewport = MediaQuery.sizeOf(context);
              final portrait =
                  viewport.width <=
                  viewport.height - MediaQuery.paddingOf(context).bottom;
              final tintedImmersive = immersive && tonal;
              final colors = Theme.of(context).colorScheme;
              final accent = ColorScheme.fromSeed(
                seedColor: _ambientColor ?? colors.primary,
                brightness: Brightness.dark,
              );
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
                        onSurface: AppArtworkColors.foreground,
                        onSurfaceVariant: AppArtworkColors.foregroundMuted,
                        primary: accent.primary,
                        onPrimary: accent.onPrimary,
                        secondary: AppArtworkColors.foregroundMuted,
                        onSecondary: AppArtworkColors.background,
                      ),
                      extensions: [
                        for (final extension in Theme.of(
                          context,
                        ).extensions.values)
                          if (extension is MeloplayThemeExtension)
                            extension.copyWith(
                              primaryColor: accent.primary,
                              secondaryColor: AppArtworkColors.foregroundMuted,
                              textColor: AppArtworkColors.foreground,
                              iconColor: AppArtworkColors.foreground,
                              surfaceSubtle: AppArtworkColors.foreground
                                  .withValues(alpha: 0.10),
                              surfaceRaised: surface,
                              onSurfaceMuted: AppArtworkColors.foregroundMuted,
                            )
                          else
                            extension,
                      ],
                      textTheme: Theme.of(context).textTheme.apply(
                        bodyColor: AppArtworkColors.foreground,
                        displayColor: AppArtworkColors.foreground,
                      ),
                    )
                  : Theme.of(context);
              return Theme(
                data: localTheme,
                child: AnnotatedRegion<SystemUiOverlayStyle>(
                  value:
                      ((cinematic && portrait && !_showLyrics) ||
                                  dark ||
                                  tintedImmersive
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
                            : AppMotion.standard,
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
                                  final landscape =
                                      constraints.maxWidth >
                                      constraints.maxHeight;
                                  return GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    excludeFromSemantics: true,
                                    onVerticalDragStart: _dragStart,
                                    onVerticalDragUpdate: _dragUpdate,
                                    onVerticalDragEnd: _dragEnd,
                                    onVerticalDragCancel: () =>
                                        _dragDistance = 0,
                                    child:
                                        RepositoryProvider<
                                          CurrentTrackLyricsCache
                                        >.value(
                                          value: _lyricsCache,
                                          child: PlayerLayout(
                                            lyricsBuilder: widget.lyricsBuilder,
                                            mediaItem: item,
                                            songModel: _songFor(state, item),
                                            screenHeight: constraints.maxHeight,
                                            isLandscape: landscape,
                                            style: preferences.style,
                                            showLyrics: _showLyrics,
                                            overArtwork:
                                                cinematic &&
                                                !_showLyrics &&
                                                !landscape,
                                            immersiveArtwork:
                                                cinematic && !landscape,
                                            immersiveSurface: surface,
                                            onToggleLyrics: () => setState(
                                              () => _showLyrics = !_showLyrics,
                                            ),
                                          ),
                                        ),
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
