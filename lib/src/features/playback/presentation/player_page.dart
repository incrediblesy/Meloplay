import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/app/navigation/show_player_sheet.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/collections/media_collection_header.dart';
import 'package:meloplay/src/shared/presentation/player/seek_bar.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_ambient_glow.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_artwork_stage.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_controls_row.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_top_header.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_track_header.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_up_next_pill.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_utility_dock.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/sleep_timer_indicator.dart';

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, this.scrollController});

  final ScrollController? scrollController;

  static const List<double> _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  Color? _ambientColor;
  int? _lastColorSongId;
  bool _showLyrics = false;

  void _handleVerticalDragStart(DragStartDetails details) {
    PlayerSheetRoute.of(context)?.startDrag();
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details, double height) {
    if (height <= 0) return;
    PlayerSheetRoute.of(context)?.updateDrag(-details.delta.dy / height);
  }

  void _handleVerticalDragEnd(DragEndDetails details, double height) {
    final route = PlayerSheetRoute.of(context);
    if (route == null) return;
    final velocity = details.primaryVelocity ?? 0;
    final progress = route.animation?.value ?? 1.0;
    final shouldDismiss = velocity > 450 || progress < 0.68;
    route.endDrag(open: !shouldDismiss, velocityPxPerSec: velocity);
  }

  void _handleVerticalDragCancel() {
    PlayerSheetRoute.of(context)?.endDrag(open: true);
  }

  void _resolveAmbientColor(int songId) {
    if (_lastColorSongId == songId) return;
    _lastColorSongId = songId;

    final cached = ArtworkColorExtractor.peek(songId);
    if (cached != null) {
      _ambientColor = cached;
      return;
    }

    unawaited(
      ArtworkColorExtractor.extractForSong(songId).then((color) {
        if (!mounted || _lastColorSongId != songId) return;
        if (color != _ambientColor) {
          setState(() => _ambientColor = color);
        }
      }),
    );
  }

  LinearGradient _buildBackgroundGradient(BuildContext context) {
    return buildCollectionAmbientGradient(
      context,
      _ambientColor,
      darkMidStop: 0.48,
      lightMidStop: 0.45,
    );
  }

  SongModel? _currentSongModel(BuildContext context, MediaItem mediaItem) {
    final playlist = context.read<PlayerBloc>().state.playlist;
    for (final song in playlist) {
      if (song.id.toString() == mediaItem.id) return song;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BlocListener<PlayerBloc, PlayerState>(
        listenWhen: (prev, curr) =>
            prev.currentSong != null &&
            curr.currentSong == null &&
            curr.playlist.isEmpty,
        listener: (context, _) {
          Navigator.of(context).maybePop();
        },
        child: BlocSelector<PlayerBloc, PlayerState, MediaItem?>(
          selector: (state) => state.currentSong,
          builder: (context, mediaItem) {
            if (mediaItem != null) {
              final songId = int.tryParse(mediaItem.id);
              if (songId != null) {
                _resolveAmbientColor(songId);
              }
            }

            var solidBackground = false;
            var playerStyle = PlayerStyle.classic;
            var bgIntensity = 0.7;
            try {
              final themeState = context
                  .select<
                    ThemeBloc,
                    ({bool solid, PlayerStyle style, double intensity})
                  >(
                    (bloc) => (
                      solid: bloc.state.playerBackgroundSolid,
                      style: bloc.state.playerStyle,
                      intensity: bloc.state.playerBackgroundIntensity,
                    ),
                  );
              solidBackground = themeState.solid;
              playerStyle = themeState.style;
              bgIntensity = themeState.intensity;
            } catch (_) {
              solidBackground = false;
              playerStyle = PlayerStyle.classic;
              bgIntensity = 0.7;
            }
            final size = MediaQuery.sizeOf(context);
            final isWideLandscape =
                size.width > size.height && size.width >= 560;
            final showImmersiveBackdrop =
                mediaItem != null &&
                playerStyle == PlayerStyle.immersive &&
                !_showLyrics &&
                !isWideLandscape;
            final isMinimal = playerStyle == PlayerStyle.minimal;
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final reduceMotion = MediaQuery.disableAnimationsOf(context);
            final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
            final effectiveBg = (isMinimal && isDark)
                ? Colors.black
                : scaffoldBg;
            final content = AnimatedContainer(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 420),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: effectiveBg,
                gradient: solidBackground || showImmersiveBackdrop || isMinimal
                    ? null
                    : _buildBackgroundGradient(context),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (showImmersiveBackdrop) ...[
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: screenHeight * 0.68,
                      child: AnimatedSwitcher(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 300),
                        child: SizedBox.expand(
                          key: ValueKey('immersive_bg_${mediaItem.id}'),
                          child: CachedArtwork(
                            id: int.tryParse(mediaItem.id) ?? 0,
                            type: ArtworkKind.audio,
                            size: null,
                            decodeSize: 1440,
                            borderRadius: 0,
                          ),
                        ),
                      ),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0.0, 0.13, 0.28, 0.44, 0.60, 0.68, 1.0],
                          colors: [
                            Colors.black.withValues(alpha: 0.72),
                            Colors.black.withValues(alpha: 0.40),
                            Colors.transparent,
                            Color.alphaBlend(
                              (_ambientColor ??
                                      Theme.of(context).colorScheme.primary)
                                  .withValues(alpha: 0.14),
                              scaffoldBg,
                            ).withValues(alpha: 0.22),
                            scaffoldBg.withValues(alpha: 0.80),
                            scaffoldBg.withValues(alpha: 0.98),
                            scaffoldBg,
                          ],
                        ),
                      ),
                    ),
                  ] else if (!solidBackground &&
                      !isMinimal &&
                      bgIntensity > 0.01)
                    Opacity(
                      opacity: bgIntensity.clamp(0.0, 1.0),
                      child: BlocSelector<PlayerBloc, PlayerState, bool>(
                        selector: (state) => state.isPlaying,
                        builder: (context, isPlaying) {
                          return PlayerAmbientGlowBackdrop(
                            isPlaying: isPlaying,
                            glowColor:
                                _ambientColor ??
                                Theme.of(context).colorScheme.primary,
                          );
                        },
                      ),
                    ),
                  Material(
                    type: MaterialType.transparency,
                    child: SafeArea(
                      child: mediaItem == null
                          ? const Center(child: CircularProgressIndicator())
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final isLandscape =
                                    constraints.maxWidth >
                                        constraints.maxHeight ||
                                    constraints.maxWidth > 680;
                                final songModel = _currentSongModel(
                                  context,
                                  mediaItem,
                                );
                                if (isLandscape) {
                                  return _buildLandscapeLayout(
                                    mediaItem,
                                    songModel,
                                    screenHeight,
                                    minimal: isMinimal,
                                  );
                                }
                                return _buildPortraitLayout(
                                  mediaItem,
                                  songModel,
                                  screenHeight,
                                  overArtwork: showImmersiveBackdrop,
                                  minimal: isMinimal,
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            );

            final enableFullScreenDrag = !_showLyrics && !isWideLandscape;
            final overlayStyle = (showImmersiveBackdrop || isDark)
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark;

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: overlayStyle,
              child: GestureDetector(
                // Disable full-screen vertical dismiss while lyrics are scrolling
                // or in landscape (where the right column scrolls independently).
                // Dragging down on PlayerTopHeader always works.
                onVerticalDragStart: enableFullScreenDrag
                    ? _handleVerticalDragStart
                    : null,
                onVerticalDragUpdate: enableFullScreenDrag
                    ? (details) =>
                          _handleVerticalDragUpdate(details, screenHeight)
                    : null,
                onVerticalDragEnd: enableFullScreenDrag
                    ? (details) => _handleVerticalDragEnd(details, screenHeight)
                    : null,
                onVerticalDragCancel: enableFullScreenDrag
                    ? _handleVerticalDragCancel
                    : null,
                child: content,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPortraitLayout(
    MediaItem mediaItem,
    SongModel? songModel,
    double screenHeight, {
    bool overArtwork = false,
    bool minimal = false,
  }) {
    return Column(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragStart: _handleVerticalDragStart,
          onVerticalDragUpdate: (d) =>
              _handleVerticalDragUpdate(d, screenHeight),
          onVerticalDragEnd: (d) => _handleVerticalDragEnd(d, screenHeight),
          onVerticalDragCancel: _handleVerticalDragCancel,
          child: PlayerTopHeader(
            mediaItem: mediaItem,
            songModel: songModel,
            showLyrics: _showLyrics,
            overArtwork: overArtwork,
          ),
        ),
        Expanded(
          child: PlayerArtworkStage(
            mediaItem: mediaItem,
            songModel: songModel,
            showLyrics: _showLyrics,
            isLandscape: false,
            ambientColor: _ambientColor,
          ),
        ),
        Flexible(
          flex: 0,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: screenHeight * 0.62),
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                14,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSize(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _showLyrics
                        ? const SizedBox.shrink()
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PlayerTrackHeader(
                                mediaItem: mediaItem,
                                songModel: songModel,
                              ),
                              const SizedBox(height: AppSpacing.smMd),
                            ],
                          ),
                  ),
                  const SeekBar(),
                  const SizedBox(height: 14),
                  const PlayerControlsRow(),
                  const SleepTimerIndicator(),
                  const SizedBox(height: 14),
                  PlayerUtilityDock(
                    mediaItem: mediaItem,
                    songModel: songModel,
                    showLyrics: _showLyrics,
                    speedOptions: PlayerPage._speedOptions,
                    onToggleLyrics: () =>
                        setState(() => _showLyrics = !_showLyrics),
                    minimal: minimal,
                  ),
                  const PlayerUpNextPill(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeLayout(
    MediaItem mediaItem,
    SongModel? songModel,
    double screenHeight, {
    bool minimal = false,
  }) {
    return Column(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragStart: _handleVerticalDragStart,
          onVerticalDragUpdate: (d) =>
              _handleVerticalDragUpdate(d, screenHeight),
          onVerticalDragEnd: (d) => _handleVerticalDragEnd(d, screenHeight),
          onVerticalDragCancel: _handleVerticalDragCancel,
          child: PlayerTopHeader(
            mediaItem: mediaItem,
            songModel: songModel,
            showLyrics: _showLyrics,
            compact: true,
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.smMd,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: _showLyrics ? 3 : 2,
                  child: PlayerArtworkStage(
                    mediaItem: mediaItem,
                    songModel: songModel,
                    showLyrics: _showLyrics,
                    isLandscape: true,
                    ambientColor: _ambientColor,
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  flex: 3,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlayerTrackHeader(
                            mediaItem: mediaItem,
                            songModel: songModel,
                          ),
                          const SizedBox(height: 10),
                          const SeekBar(),
                          const SizedBox(height: 10),
                          const PlayerControlsRow(),
                          const SleepTimerIndicator(),
                          const SizedBox(height: 10),
                          PlayerUtilityDock(
                            mediaItem: mediaItem,
                            songModel: songModel,
                            showLyrics: _showLyrics,
                            speedOptions: PlayerPage._speedOptions,
                            onToggleLyrics: () =>
                                setState(() => _showLyrics = !_showLyrics),
                            minimal: minimal,
                          ),
                          const PlayerUpNextPill(),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
