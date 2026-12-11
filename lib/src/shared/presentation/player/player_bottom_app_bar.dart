import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/player_sheet_controller.dart';
import 'package:meloplay/src/app/navigation/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/play_pause_button.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class PlayerBottomAppBar extends StatefulWidget {
  const PlayerBottomAppBar({
    super.key,
    this.overlayPreview = false,
    this.hideQueueButton = false,
  });

  /// When true, renders only the inner rounded mini-player card without
  /// outer [SafeArea]/[Padding] so it can be layered directly over a
  /// collapsing [PlayerPage] at the exact measured bar rect.
  final bool overlayPreview;

  /// Suppresses the queue button when the preview originates from `QueuePage`.
  final bool hideQueueButton;

  @override
  State<PlayerBottomAppBar> createState() => _PlayerBottomAppBarState();
}

class _PlayerBottomAppBarState extends State<PlayerBottomAppBar>
    with TickerProviderStateMixin {
  final GlobalKey _barKey = GlobalKey();
  double _swipeOffsetX = 0;
  InteractivePlayerSheetDrag? _activeDrag;
  InteractivePlayerSheetDrag? _closingDrag;
  int? _prewarmedColorSongId;
  PlayerSheetController? _sheetController;
  PlayerSheetAnchor? _registeredAnchor;
  double _latestBarRadius = 16.0;
  bool _latestIsQueueRoute = false;

  void _prewarmAmbientColor(MediaItem? item) {
    final songId = int.tryParse(item?.id ?? '');
    if (songId == null || songId == _prewarmedColorSongId) return;
    _prewarmedColorSongId = songId;
    if (ArtworkColorExtractor.peek(songId) == null) {
      unawaited(ArtworkColorExtractor.extractForSong(songId));
    }
  }

  Rect? _measureBarRect() {
    final box = _barKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.overlayPreview) return;
    final nextController = PlayerSheetScope.maybeOf(context);
    if (nextController != _sheetController) {
      if (_registeredAnchor != null) {
        _sheetController?.unregisterAnchor(_registeredAnchor!);
      }
      _sheetController = nextController;
      if (nextController != null) {
        _registeredAnchor ??= PlayerSheetAnchor(
          measureBarRect: _measureBarRect,
          barRadius: () => _latestBarRadius,
          isQueueRoute: _latestIsQueueRoute,
          buildOverlay: () => PlayerBottomAppBar(
            overlayPreview: true,
            hideQueueButton: _latestIsQueueRoute,
          ),
        );
        nextController.registerAnchor(_registeredAnchor!);
      }
    }
  }

  @override
  void dispose() {
    if (_registeredAnchor != null) {
      _sheetController?.unregisterAnchor(_registeredAnchor!);
      _registeredAnchor = null;
    }
    _activeDrag?.dispose();
    _closingDrag?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<PlayerBloc, PlayerState, MediaItem?>(
      selector: (state) => state.currentSong,
      builder: (context, mediaItem) {
        _prewarmAmbientColor(mediaItem);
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
    final isAmoled = ThemeColors.isAmoled(context);
    final isNarrow = MediaQuery.sizeOf(context).width < 360;
    final baseBarColor = ThemeColors.miniPlayerSurface(context);
    final accent = colorScheme.primary;
    final barColor = isAmoled ? const Color(0xFF000000) : baseBarColor;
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
    final isQueueRoute =
        widget.hideQueueButton ||
        ModalRoute.of(context)?.settings.name == AppRouter.queueRoute;
    final barRadius = isFloating ? 26.0 : 16.0;
    final artworkRadius = isFloating ? 20.0 : 10.0;
    _latestBarRadius = barRadius;
    _latestIsQueueRoute = isQueueRoute;
    final barPadding = isFloating
        ? const EdgeInsets.fromLTRB(14, 0, 14, 8)
        : const EdgeInsets.fromLTRB(8, 0, 8, 4);

    final artworkWidget = CachedArtwork(
      id: int.tryParse(mediaItem.id) ?? 0,
      type: ArtworkKind.audio,
      size: 40,
      decodeSize: 256,
      borderRadius: artworkRadius,
    );

    final sheetController = PlayerSheetScope.maybeOf(context);

    final card = AnimatedContainer(
      key: widget.overlayPreview ? null : _barKey,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: barColor,
        borderRadius: BorderRadius.circular(barRadius),
        boxShadow: isAmoled
            ? const []
            : [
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
                      sourceBorderRadius: barRadius,
                      sourceOverlay: PlayerBottomAppBar(
                        overlayPreview: true,
                        hideQueueButton: isQueueRoute,
                      ),
                      sourceAnchor: _registeredAnchor,
                    );
                  }
                  _activeDrag!.update(-details.delta.dy / screenHeight);
                },
                onVerticalDragEnd: (details) {
                  final drag = _activeDrag;
                  _activeDrag = null;
                  if (drag == null) return;
                  final velocity = details.primaryVelocity ?? 0;
                  final shouldOpen = velocity < -450 || drag.progress > 0.32;
                  if (shouldOpen) {
                    HapticFeedback.lightImpact();
                  } else {
                    _closingDrag?.dispose();
                    _closingDrag = drag;
                  }
                  drag.finish(open: shouldOpen, velocityPxPerSec: velocity);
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
                    _swipeOffsetX = (_swipeOffsetX + details.delta.dx).clamp(
                      -42.0,
                      42.0,
                    );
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
                    sourceBorderRadius: barRadius,
                    sourceOverlay: PlayerBottomAppBar(
                      overlayPreview: true,
                      hideQueueButton: isQueueRoute,
                    ),
                    sourceAnchor: _registeredAnchor,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 3, 6, 0),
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
                              layoutBuilder: (currentChild, previousChildren) =>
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
                                crossAxisAlignment: CrossAxisAlignment.start,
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
                        const SizedBox(width: 2),
                        if (!isNarrow)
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
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
                            ),
                          ),
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent.withValues(
                              alpha: isAmoled ? 0.18 : (isDark ? 0.24 : 0.14),
                            ),
                          ),
                          child: PlayPauseButton(
                            width: 24,
                            color: colorScheme.onSurface,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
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
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 48,
                            height: 48,
                          ),
                        ),
                        if (showQueueButton && !isNarrow && !isQueueRoute)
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
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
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
    );

    if (widget.overlayPreview) {
      return RepaintBoundary(
        key: const ValueKey('active_mini_player_overlay'),
        child: card,
      );
    }

    final bar = RepaintBoundary(
      key: const ValueKey('active_mini_player'),
      child: SafeArea(
        top: false,
        child: Padding(padding: barPadding, child: card),
      ),
    );

    if (sheetController == null) return bar;

    return ValueListenableBuilder<double>(
      valueListenable: sheetController.progress,
      builder: (_, progress, child) {
        final hideUnderlying =
            progress > 0.001 &&
            _registeredAnchor != null &&
            sheetController.activeSourceAnchor.value == _registeredAnchor;
        return Visibility(
          visible: !hideUnderlying,
          maintainSize: true,
          maintainAnimation: true,
          maintainState: true,
          child: child!,
        );
      },
      child: bar,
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
                final l10n = AppLocalizations.of(context);
                final seekStepMs = totalMs ~/ 20;
                String semanticPosition(int milliseconds) =>
                    '${milliseconds ~/ 1000} / ${totalMs ~/ 1000}';
                return Semantics(
                  label: l10n.tr('playbackProgress'),
                  value: semanticPosition(posMs),
                  slider: true,
                  enabled: totalMs > 0,
                  increasedValue: totalMs > 0
                      ? semanticPosition((posMs + seekStepMs).clamp(0, totalMs))
                      : null,
                  decreasedValue: totalMs > 0
                      ? semanticPosition((posMs - seekStepMs).clamp(0, totalMs))
                      : null,
                  onIncrease: totalMs > 0
                      ? () => context.read<PlayerBloc>().add(
                          PlayerSeek(
                            Duration(
                              milliseconds: (posMs + seekStepMs).clamp(
                                0,
                                totalMs,
                              ),
                            ),
                          ),
                        )
                      : null,
                  onDecrease: totalMs > 0
                      ? () => context.read<PlayerBloc>().add(
                          PlayerSeek(
                            Duration(
                              milliseconds: (posMs - seekStepMs).clamp(
                                0,
                                totalMs,
                              ),
                            ),
                          ),
                        )
                      : null,
                  child: GestureDetector(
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
                      height: 20,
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
                                backgroundColor: colorScheme.onSurface
                                    .withValues(alpha: 0.12),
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
