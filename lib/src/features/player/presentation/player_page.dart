import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/seek_bar.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_ambient_glow.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_artwork_stage.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_chrome_widgets.dart';
import 'package:meloplay/src/features/player/presentation/widgets/sleep_timer_indicator.dart';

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
    if (_ambientColor == null) {
      return ThemeColors.gradient(context);
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isAmoled = ThemeColors.isAmoled(context);
    if (isDark) {
      final base = isAmoled ? const Color(0xFF000000) : const Color(0xFF0B0B10);
      final bottom = isAmoled
          ? const Color(0xFF000000)
          : const Color(0xFF08080C);
      final topTint = Color.alphaBlend(
        _ambientColor!.withValues(alpha: isAmoled ? 0.24 : 0.36),
        isAmoled ? const Color(0xFF050508) : const Color(0xFF0E0E14),
      );
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.48, 1.0],
        colors: [topTint, base, bottom],
      );
    }
    final topTint = Color.alphaBlend(
      _ambientColor!.withValues(alpha: 0.16),
      const Color(0xFFF6F7FB),
    );
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: const [0.0, 0.45, 1.0],
      colors: [topTint, const Color(0xFFFAFAFC), const Color(0xFFFFFFFF)],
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
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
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

            return GestureDetector(
              // Disable full-screen vertical dismiss while lyrics are scrolling
              // so swiping through lyrics never accidentally closes the player.
              onVerticalDragEnd: _showLyrics
                  ? null
                  : (details) {
                      if ((details.primaryVelocity ?? 0) > 450) {
                        Navigator.of(context).pop();
                      }
                    },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  gradient: _buildBackgroundGradient(context),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    BlocSelector<PlayerBloc, PlayerState, bool>(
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
                                    );
                                  }
                                  return _buildPortraitLayout(
                                    mediaItem,
                                    songModel,
                                  );
                                },
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPortraitLayout(MediaItem mediaItem, SongModel? songModel) {
    return Column(
      children: [
        PlayerTopHeader(
          mediaItem: mediaItem,
          songModel: songModel,
          showLyrics: _showLyrics,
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
        Padding(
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
                duration: const Duration(milliseconds: 220),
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
              ),
              const PlayerUpNextPill(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeLayout(MediaItem mediaItem, SongModel? songModel) {
    return Column(
      children: [
        PlayerTopHeader(
          mediaItem: mediaItem,
          songModel: songModel,
          showLyrics: _showLyrics,
          compact: true,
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
