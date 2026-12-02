import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/buttons/animated_favorite_button.dart';
import 'package:meloplay/src/core/shared/buttons/next_button.dart';
import 'package:meloplay/src/core/shared/buttons/play_pause_button.dart';
import 'package:meloplay/src/core/shared/buttons/previous_button.dart';
import 'package:meloplay/src/core/shared/buttons/repeat_button.dart';
import 'package:meloplay/src/core/shared/buttons/shuffle_button.dart';
import 'package:meloplay/src/core/shared/cached_artwork.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';
import 'package:meloplay/src/core/shared/seek_bar.dart';
import 'package:meloplay/src/core/shared/sleep_timer_dialog.dart';
import 'package:meloplay/src/core/shared/track_info_sheet.dart';
import 'package:meloplay/src/core/shared/up_next_sheet.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/player/presentation/widgets/playback_speed_sheet.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_ambient_glow.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_dock_action.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_lyrics_view.dart';
import 'package:meloplay/src/features/player/presentation/widgets/sleep_timer_indicator.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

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

    ArtworkColorExtractor.extractForSong(songId).then((color) {
      if (!mounted || _lastColorSongId != songId) return;
      if (color != _ambientColor) {
        setState(() => _ambientColor = color);
      }
    });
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
    } else {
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
            onVerticalDragEnd: (details) {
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
                            _ambientColor ?? Theme.of(context).colorScheme.primary,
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
                                if (isLandscape) {
                                  return _buildLandscapeLayout(
                                    context,
                                    mediaItem,
                                  );
                                }
                                return _buildPortraitLayout(context, mediaItem);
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

  Widget _buildTopHeader(
    BuildContext context,
    MediaItem mediaItem, {
    bool compact = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(8, 2, 8, 0)
          : const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: Column(
        children: [
          if (!compact)
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          Row(
            children: [
              SizedBox(
                width: 48,
                child: IconButton(
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 30,
                    color: colorScheme.onSurface,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: AppLocalizations.of(context).tr('close'),
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _showLyrics
                      ? [
                          MarqueeText(
                            mediaItem.title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (mediaItem.artist != null &&
                              mediaItem.artist!.isNotEmpty)
                            MarqueeText(
                              mediaItem.artist!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.62,
                                ),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ]
                      : [
                          Text(
                            AppLocalizations.of(context).tr('nowPlaying'),
                            style: TextStyle(
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.52,
                              ),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                            ),
                          ),
                          if (mediaItem.album != null &&
                              mediaItem.album!.isNotEmpty)
                            MarqueeText(
                              mediaItem.album!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.85,
                                ),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                ),
              ),
              SizedBox(
                width: 48,
                child: IconButton(
                  icon: Icon(
                    Icons.queue_music_rounded,
                    color: colorScheme.onSurface,
                  ),
                  onPressed: () => showUpNextSheet(context),
                  tooltip: AppLocalizations.of(context).tr('upNext'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMainStage(
    BuildContext context,
    MediaItem mediaItem, {
    required bool isLandscape,
  }) {
    final songModel = _currentSongModel(context, mediaItem);
    final showingLyrics = _showLyrics && songModel != null;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: showingLyrics
          ? PlayerLyricsView(
              key: const ValueKey('player_lyrics_stage'),
              song: songModel,
            )
          : Padding(
              key: const ValueKey('player_artwork_stage'),
              padding: isLandscape
                  ? EdgeInsets.zero
                  : const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              child: Center(child: _buildArtwork(context, mediaItem)),
            ),
    );
  }

  Widget _buildPortraitLayout(BuildContext context, MediaItem mediaItem) {
    return Column(
      children: [
        _buildTopHeader(context, mediaItem),
        Expanded(
          child: _buildMainStage(context, mediaItem, isLandscape: false),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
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
                          _buildTrackHeader(context, mediaItem),
                          const SizedBox(height: 12),
                        ],
                      ),
              ),
              const SeekBar(),
              const SizedBox(height: 14),
              _buildControlButtons(context),
              const SleepTimerIndicator(),
              const SizedBox(height: 14),
              _buildUtilityDock(context, mediaItem),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLandscapeLayout(BuildContext context, MediaItem mediaItem) {
    return Column(
      children: [
        _buildTopHeader(context, mediaItem, compact: true),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
            child: Row(
              children: [
                Expanded(
                  flex: _showLyrics ? 3 : 2,
                  child: _buildMainStage(context, mediaItem, isLandscape: true),
                ),
                const SizedBox(width: 24),
                Expanded(
                  flex: 3,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildTrackHeader(context, mediaItem),
                          const SizedBox(height: 10),
                          const SeekBar(),
                          const SizedBox(height: 10),
                          _buildControlButtons(context),
                          const SleepTimerIndicator(),
                          const SizedBox(height: 10),
                          _buildUtilityDock(context, mediaItem),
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

  Widget _buildArtwork(BuildContext context, MediaItem mediaItem) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final artSize = constraints.biggest.shortestSide.clamp(0.0, 340.0);

        return GestureDetector(
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -240) {
              HapticFeedback.selectionClick();
              context.read<PlayerBloc>().add(PlayerNext());
            } else if (v > 240) {
              HapticFeedback.selectionClick();
              context.read<PlayerBloc>().add(
                const PlayerPrevious(forceSkip: true),
              );
            }
          },
          child: BlocSelector<PlayerBloc, PlayerState, bool>(
            selector: (state) => state.isPlaying,
            builder: (context, isPlaying) {
              return AnimatedScale(
                scale: isPlaying ? 1.0 : 0.92,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                child: Hero(
                  tag: 'now_playing_artwork',
                  child: Container(
                    width: artSize,
                    height: artSize,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: (_ambientColor ?? Colors.black).withValues(
                            alpha: isDark ? (isPlaying ? 0.46 : 0.28) : 0.20,
                          ),
                          blurRadius: isPlaying ? 34 : 20,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: CachedArtwork(
                      id: int.tryParse(mediaItem.id) ?? 0,
                      type: ArtworkKind.audio,
                      size: artSize,
                      decodeSize: 900,
                      borderRadius: 24,
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildTrackHeader(BuildContext context, MediaItem mediaItem) {
    final colorScheme = Theme.of(context).colorScheme;
    final songModel = _currentSongModel(context, mediaItem);
    final ext = songModel?.fileExtension.toUpperCase();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previousChildren, ?currentChild],
            ),
            child: Column(
              key: ValueKey(mediaItem.id),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MarqueeText(
                  mediaItem.title,
                  style: TextStyle(
                    fontSize: 19,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Flexible(
                      child: MarqueeText(
                        mediaItem.artist ?? 'Unknown Artist',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: colorScheme.onSurface.withValues(alpha: 0.64),
                        ),
                      ),
                    ),
                    if (ext != null && ext.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          ext,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        StreamBuilder<Set<String>>(
          stream: context.read<SongBloc>().favoritesStream,
          builder: (context, _) {
            return BlocBuilder<SongBloc, SongState>(
              builder: (context, state) {
                return AnimatedFavoriteButton(
                  isFavorite: context.read<SongBloc>().isFavorite(mediaItem.id),
                  mediaItem: mediaItem,
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildControlButtons(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SizedBox(width: 44, height: 44, child: Center(child: ShuffleButton())),
        const SizedBox(width: 44, height: 44, child: Center(child: PreviousButton())),
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary,
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(alpha: 0.34),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Center(
            child: PlayPauseButton(width: 26, color: colorScheme.onPrimary),
          ),
        ),
        const SizedBox(width: 44, height: 44, child: Center(child: NextButton())),
        const SizedBox(width: 44, height: 44, child: Center(child: RepeatButton())),
      ],
    );
  }

  Widget _buildUtilityDock(BuildContext context, MediaItem mediaItem) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: ThemeColors.cardSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: PlayerDockAction(
              icon: _showLyrics
                  ? Icons.lyrics_rounded
                  : Icons.lyrics_outlined,
              label: AppLocalizations.of(context).tr('lyrics'),
              isActive: _showLyrics,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _showLyrics = !_showLyrics);
              },
            ),
          ),
          Expanded(
            child: BlocSelector<PlayerBloc, PlayerState, double>(
              selector: (state) => state.speed,
              builder: (context, speed) {
                return PlayerDockAction(
                  icon: Icons.speed_rounded,
                  label: speed == 1.0 ? '1x' : '${speed}x',
                  isActive: speed != 1.0,
                  onTap: () => showPlaybackSpeedSheet(
                    context,
                    currentSpeed: speed,
                    speedOptions: PlayerPage._speedOptions,
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: PlayerDockAction(
              icon: Icons.equalizer_rounded,
              label: AppLocalizations.of(context).tr('eq'),
              onTap: () =>
                  Navigator.of(context).pushNamed(AppRouter.equalizerRoute),
            ),
          ),
          Expanded(
            child: BlocSelector<PlayerBloc, PlayerState, bool>(
              selector: (state) => state.isSleepTimerActive,
              builder: (context, isActive) {
                return PlayerDockAction(
                  icon: isActive
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                  label: AppLocalizations.of(context).tr('timer'),
                  isActive: isActive,
                  onTap: () => showSleepTimerSheet(context),
                );
              },
            ),
          ),
          Expanded(
            child: PlayerDockAction(
              icon: Icons.info_outline_rounded,
              label: AppLocalizations.of(context).tr('info'),
              onTap: () {
                final song = _currentSongModel(context, mediaItem);
                if (song != null) showTrackInfoSheet(context, song);
              },
            ),
          ),
        ],
      ),
    );
  }
}
