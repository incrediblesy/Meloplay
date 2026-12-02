import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/helpers/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/buttons/play_pause_button.dart';
import 'package:meloplay/src/core/shared/cached_artwork.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class PlayerBottomAppBar extends StatefulWidget {
  const PlayerBottomAppBar({super.key});

  @override
  State<PlayerBottomAppBar> createState() => _PlayerBottomAppBarState();
}

class _PlayerBottomAppBarState extends State<PlayerBottomAppBar> {
  int? _lastColorSongId;
  Color? _artworkAccent;
  double _swipeOffsetX = 0;

  void _resolveArtworkAccent(int songId) {
    if (_lastColorSongId == songId) return;
    _lastColorSongId = songId;
    final cached = ArtworkColorExtractor.peek(songId);
    if (cached != null) {
      _artworkAccent = cached;
      return;
    }
    ArtworkColorExtractor.extractForSong(songId).then((color) {
      if (!mounted || _lastColorSongId != songId) return;
      if (color != _artworkAccent) {
        setState(() => _artworkAccent = color);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<PlayerBloc, PlayerState, MediaItem?>(
      selector: (state) => state.currentSong,
      builder: (context, mediaItem) {
        if (mediaItem != null) {
          final songId = int.tryParse(mediaItem.id);
          if (songId != null) {
            _resolveArtworkAccent(songId);
          }
        }
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.3),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: mediaItem == null
              ? const SizedBox.shrink(key: ValueKey('empty_mini_player'))
              : _buildBar(context, mediaItem),
        );
      },
    );
  }

  Widget _buildBar(BuildContext context, MediaItem mediaItem) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseSurface = ThemeColors.miniPlayerSurface(context);
    final accent = _artworkAccent ?? colorScheme.primary;
    final barColor = _artworkAccent != null
        ? Color.alphaBlend(
            _artworkAccent!.withValues(alpha: isDark ? 0.10 : 0.06),
            baseSurface,
          )
        : baseSurface;

    final artworkWidget = CachedArtwork(
      id: int.tryParse(mediaItem.id) ?? 0,
      type: ArtworkKind.audio,
      size: 42,
      decodeSize: 256,
      borderRadius: 10,
    );

    return RepaintBoundary(
      key: const ValueKey('active_mini_player'),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: accent.withValues(alpha: isDark ? 0.24 : 0.18),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.44 : 0.11),
                  blurRadius: isDark ? 14 : 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragEnd: (details) {
                        if ((details.primaryVelocity ?? 0) < -180) {
                          HapticFeedback.lightImpact();
                          showPlayerSheet(context);
                        }
                      },
                      onHorizontalDragUpdate: (details) {
                        setState(() {
                          _swipeOffsetX = (_swipeOffsetX + details.delta.dx)
                              .clamp(-42.0, 42.0);
                        });
                      },
                      onHorizontalDragEnd: (details) {
                        final v = details.primaryVelocity ?? 0;
                        final offset = _swipeOffsetX;
                        setState(() => _swipeOffsetX = 0);
                        if (v < -220 || offset <= -34) {
                          HapticFeedback.selectionClick();
                          context.read<PlayerBloc>().add(PlayerNext());
                        } else if (v > 220 || offset >= 34) {
                          HapticFeedback.selectionClick();
                          context.read<PlayerBloc>().add(
                            const PlayerPrevious(forceSkip: true),
                          );
                        }
                      },
                      onHorizontalDragCancel: () {
                        if (_swipeOffsetX != 0) {
                          setState(() => _swipeOffsetX = 0);
                        }
                      },
                      child: InkWell(
                        onTap: () => showPlayerSheet(context),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 5, 6, 1),
                          child: Row(
                            children: [
                              Hero(
                                tag: 'now_playing_artwork',
                                child: artworkWidget,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: AnimatedContainer(
                                  duration: _swipeOffsetX == 0
                                      ? const Duration(milliseconds: 180)
                                      : Duration.zero,
                                  curve: Curves.easeOutCubic,
                                  transform: Matrix4.translationValues(
                                    _swipeOffsetX * 0.45,
                                    0,
                                    0,
                                  ),
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 220),
                                    switchInCurve: Curves.easeOutCubic,
                                    layoutBuilder:
                                        (currentChild, previousChildren) =>
                                            Stack(
                                              alignment: Alignment.centerLeft,
                                              children: [
                                                ...previousChildren,
                                                ?currentChild,
                                              ],
                                            ),
                                    child: Column(
                                      key: ValueKey(mediaItem.id),
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        MarqueeText(
                                          mediaItem.title,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: colorScheme.onSurface,
                                            letterSpacing: -0.1,
                                          ),
                                        ),
                                        const SizedBox(height: 1.5),
                                        MarqueeText(
                                          mediaItem.artist ?? 'Unknown Artist',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.62),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                context.read<PlayerBloc>().add(
                                  const PlayerPrevious(),
                                );
                              },
                              icon: const Icon(Icons.skip_previous_rounded),
                              iconSize: 21,
                              tooltip: AppLocalizations.of(
                                context,
                              ).tr('previous'),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                            ),
                            Container(
                              width: 42,
                              height: 42,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accent.withValues(
                                  alpha: isDark ? 0.28 : 0.16,
                                ),
                              ),
                              child: PlayPauseButton(
                                width: 22,
                                color: colorScheme.onSurface,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 42,
                                  height: 42,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                context.read<PlayerBloc>().add(PlayerNext());
                              },
                              icon: const Icon(Icons.skip_next_rounded),
                              iconSize: 21,
                              tooltip: AppLocalizations.of(context).tr('next'),
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 32,
                                minHeight: 32,
                              ),
                            ),
                            if (ModalRoute.of(context)?.settings.name !=
                                AppRouter.queueRoute)
                              IconButton(
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  Navigator.of(
                                    context,
                                  ).pushNamed(AppRouter.queueRoute);
                                },
                                icon: const Icon(Icons.queue_music_rounded),
                                iconSize: 20,
                                tooltip: AppLocalizations.of(
                                  context,
                                ).tr('playQueue'),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const _MiniProgressBar(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniProgressBar extends StatefulWidget {
  const _MiniProgressBar();

  @override
  State<_MiniProgressBar> createState() => _MiniProgressBarState();
}

class _MiniProgressBarState extends State<_MiniProgressBar> {
  double? _dragProgress;

  void _updateDrag(double localX, double width) {
    if (width <= 0) return;
    setState(() {
      _dragProgress = (localX / width).clamp(0.0, 1.0);
    });
  }

  void _commitSeek(int totalMs) {
    final p = _dragProgress;
    setState(() => _dragProgress = null);
    if (p == null || totalMs <= 0) return;
    HapticFeedback.selectionClick();
    context.read<PlayerBloc>().add(
      PlayerSeek(Duration(milliseconds: (totalMs * p).round())),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return RepaintBoundary(
      child: BlocBuilder<PlayerBloc, PlayerState>(
        buildWhen: (prev, curr) =>
            prev.position != curr.position || prev.duration != curr.duration,
        builder: (context, state) {
          final totalMs = state.duration.inMilliseconds;
          final posMs = state.position.inMilliseconds;
          final progress =
              _dragProgress ??
              (totalMs > 0 ? (posMs / totalMs).clamp(0.0, 1.0) : 0.0);
          final isDragging = _dragProgress != null;

          return Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: totalMs > 0
                      ? (d) {
                          _updateDrag(d.localPosition.dx, width);
                          _commitSeek(totalMs);
                        }
                      : null,
                  onHorizontalDragStart: totalMs > 0
                      ? (d) {
                          HapticFeedback.selectionClick();
                          _updateDrag(d.localPosition.dx, width);
                        }
                      : null,
                  onHorizontalDragUpdate: totalMs > 0
                      ? (d) => _updateDrag(d.localPosition.dx, width)
                      : null,
                  onHorizontalDragEnd: totalMs > 0
                      ? (_) => _commitSeek(totalMs)
                      : null,
                  onHorizontalDragCancel: () =>
                      setState(() => _dragProgress = null),
                  child: SizedBox(
                    height: 16,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            height: isDragging ? 4.5 : 3.0,
                            child: LinearProgressIndicator(
                              value: progress,
                              backgroundColor: colorScheme.onSurface.withValues(
                                alpha: 0.14,
                              ),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: (width * progress - (isDragging ? 6.0 : 4.0))
                              .clamp(0.0, (width - (isDragging ? 12.0 : 8.0)).clamp(0.0, double.infinity)),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            width: isDragging ? 12 : 8,
                            height: isDragging ? 12 : 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colorScheme.primary,
                              boxShadow: [
                                BoxShadow(
                                  color: colorScheme.primary.withValues(
                                    alpha: isDragging ? 0.5 : 0.25,
                                  ),
                                  blurRadius: isDragging ? 6 : 3,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
