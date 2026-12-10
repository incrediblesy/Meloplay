import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/player/buttons/play_pause_button.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/core/shared/layout/marquee_text.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class PlayerBottomAppBar extends StatefulWidget {
  const PlayerBottomAppBar({super.key});

  @override
  State<PlayerBottomAppBar> createState() => _PlayerBottomAppBarState();
}

class _PlayerBottomAppBarState extends State<PlayerBottomAppBar>
    with TickerProviderStateMixin {
  final GlobalKey _barKey = GlobalKey();
  double _swipeOffsetX = 0;
  InteractivePlayerSheetDrag? _activeDrag;
  InteractivePlayerSheetDrag? _closingDrag;

  Rect? _measureBarRect() {
    final box = _barKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  void dispose() {
    _activeDrag?.dispose();
    _closingDrag?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<PlayerBloc, PlayerState, MediaItem?>(
      selector: (state) => state.currentSong,
      builder: (context, mediaItem) {
        return AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 280),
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
    final baseBarColor = ThemeColors.miniPlayerSurface(context);
    final accent = colorScheme.primary;
    final barColor = Color.alphaBlend(
      accent.withValues(alpha: isDark ? 0.08 : 0.05),
      baseBarColor,
    );
    var isFloating = false;
    var showQueueButton = true;
    try {
      isFloating = context.select<ThemeBloc, bool>(
        (bloc) => bloc.state.floatingMiniPlayer,
      );
      showQueueButton = context.select<ThemeBloc, bool>(
        (bloc) => bloc.state.showMiniPlayerQueue,
      );
    } catch (_) {
      isFloating = false;
      showQueueButton = true;
    }
    final barRadius = isFloating ? 26.0 : 16.0;
    final barPadding = isFloating
        ? const EdgeInsets.fromLTRB(14, 0, 14, 8)
        : const EdgeInsets.fromLTRB(8, 0, 8, 4);

    final artworkWidget = CachedArtwork(
      id: int.tryParse(mediaItem.id) ?? 0,
      type: ArtworkKind.audio,
      size: 40,
      decodeSize: 256,
      borderRadius: isFloating ? 20 : 10,
    );

    return RepaintBoundary(
      key: const ValueKey('active_mini_player'),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: barPadding,
          child: AnimatedContainer(
            key: _barKey,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(barRadius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: isDark
                        ? (isFloating ? 0.44 : 0.34)
                        : (isFloating ? 0.14 : 0.09),
                  ),
                  blurRadius: isDark
                      ? (isFloating ? 16 : 12)
                      : (isFloating ? 10 : 8),
                  offset: Offset(0, isFloating ? 4 : 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(barRadius),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: (details) {
                        final screenHeight = MediaQuery.sizeOf(context).height;
                        if (screenHeight <= 0) return;
                        if (_activeDrag == null) {
                          // Only start pulling the player sheet up once the
                          // user drags upward (ignore accidental downward drags).
                          if (details.delta.dy >= 0) return;
                          _closingDrag?.dispose();
                          _closingDrag = null;
                          HapticFeedback.selectionClick();
                          _activeDrag = InteractivePlayerSheetDrag.start(
                            context: context,
                            vsync: this,
                            sourceRect: _measureBarRect(),
                          );
                        }
                        _activeDrag!.update(-details.delta.dy / screenHeight);
                      },
                      onVerticalDragEnd: (details) {
                        final drag = _activeDrag;
                        _activeDrag = null;
                        if (drag == null) return;
                        final velocity = details.primaryVelocity ?? 0;
                        final shouldOpen =
                            velocity < -450 || drag.progress > 0.32;
                        if (shouldOpen) {
                          HapticFeedback.lightImpact();
                        } else {
                          _closingDrag?.dispose();
                          _closingDrag = drag;
                        }
                        drag.finish(
                          open: shouldOpen,
                          velocityPxPerSec: velocity,
                        );
                      },
                      onVerticalDragCancel: () {
                        final drag = _activeDrag;
                        _activeDrag = null;
                        if (drag != null) {
                          _closingDrag?.dispose();
                          _closingDrag = drag;
                          drag.finish(open: false);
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
                        onTap: () => showPlayerSheet(
                          context,
                          sourceRect: _measureBarRect(),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 5, 6, 1),
                          child: Row(
                            children: [
                              artworkWidget,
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
                                          mediaItem.artist ??
                                              AppLocalizations.of(context)
                                                  .tr('unknownArtist'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: ThemeColors.onSurfaceMuted(
                                              context,
                                            ),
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
                                tooltip: AppLocalizations.of(context)
                                    .tr('previous'),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                              ),
                              Container(
                                width: 38,
                                height: 38,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: accent.withValues(
                                    alpha: isDark ? 0.24 : 0.14,
                                  ),
                                ),
                                child: PlayPauseButton(
                                  width: 21,
                                  color: colorScheme.onSurface,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                    width: 38,
                                    height: 38,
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
                                tooltip: AppLocalizations.of(context)
                                    .tr('next'),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                              ),
                              if (showQueueButton &&
                                  ModalRoute.of(context)?.settings.name !=
                                      AppRouter.queueRoute)
                                IconButton(
                                  onPressed: () {
                                    HapticFeedback.selectionClick();
                                    Navigator.of(context)
                                        .pushNamed(AppRouter.queueRoute);
                                  },
                                  icon: const Icon(Icons.queue_music_rounded),
                                  iconSize: 20,
                                  tooltip: AppLocalizations.of(context)
                                      .tr('playQueue'),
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
  double? _pendingSeekProgress;
  Timer? _pendingSeekTimer;

  @override
  void dispose() {
    _pendingSeekTimer?.cancel();
    super.dispose();
  }

  void _updateDrag(double localX, double width) {
    if (width <= 0) return;
    _pendingSeekTimer?.cancel();
    setState(() {
      _pendingSeekProgress = null;
      _dragProgress = (localX / width).clamp(0.0, 1.0);
    });
  }

  void _commitSeek(int totalMs) {
    final p = _dragProgress;
    if (p == null || totalMs <= 0) {
      setState(() => _dragProgress = null);
      return;
    }
    _pendingSeekTimer?.cancel();
    setState(() {
      _dragProgress = null;
      _pendingSeekProgress = p;
    });
    _pendingSeekTimer = Timer(const Duration(milliseconds: 450), () {
      if (mounted && _pendingSeekProgress != null) {
        setState(() => _pendingSeekProgress = null);
      }
    });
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
          final liveProgress = totalMs > 0
              ? (posMs / totalMs).clamp(0.0, 1.0)
              : 0.0;
          if (_pendingSeekProgress != null &&
              (liveProgress - _pendingSeekProgress!).abs() < 0.03) {
            _pendingSeekProgress = null;
            _pendingSeekTimer?.cancel();
          }
          final progress =
              _dragProgress ?? _pendingSeekProgress ?? liveProgress;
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
                    height: 14,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            height: isDragging ? 4.0 : 2.0,
                            child: LinearProgressIndicator(
                              value: progress,
                              backgroundColor: colorScheme.onSurface.withValues(
                                alpha: 0.12,
                              ),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: (width * progress - 5.5).clamp(
                            0.0,
                            (width - 11.0).clamp(0.0, double.infinity),
                          ),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 120),
                            opacity: isDragging ? 1.0 : 0.0,
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 120),
                              scale: isDragging ? 1.0 : 0.4,
                              child: Container(
                                width: 11,
                                height: 11,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: colorScheme.primary,
                                  boxShadow: [
                                    BoxShadow(
                                      color: colorScheme.primary.withValues(
                                        alpha: 0.45,
                                      ),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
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
