import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/buttons/play_pause_button.dart';
import 'package:meloplay/src/core/shared/cached_artwork.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

class PlayerBottomAppBar extends StatelessWidget {
  const PlayerBottomAppBar({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocSelector<PlayerBloc, PlayerState, MediaItem?>(
      selector: (state) => state.currentSong,
      builder: (context, mediaItem) {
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
    final barColor = ThemeColors.miniPlayerSurface(context);

    return SafeArea(
      key: const ValueKey('active_mini_player'),
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -180) {
              showPlayerSheet(context);
            }
          },
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            if (v < -220) {
              context.read<PlayerBloc>().add(PlayerNext());
            } else if (v > 220) {
              context.read<PlayerBloc>().add(PlayerPrevious());
            }
          },
          child: Material(
            color: barColor,
            elevation: isDark ? 8 : 4,
            shadowColor: Colors.black.withValues(alpha: isDark ? 0.55 : 0.14),
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => showPlayerSheet(context),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(
                      alpha: isDark ? 0.25 : 0.45,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                      child: Row(
                        children: [
                          Hero(
                            tag: 'now_playing_artwork',
                            child: CachedArtwork(
                              id: int.tryParse(mediaItem.id) ?? 0,
                              type: ArtworkType.AUDIO,
                              size: 46,
                              decodeSize: 256,
                              borderRadius: 11,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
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
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: colorScheme.onSurface,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  MarqueeText(
                                    mediaItem.artist ?? 'Unknown Artist',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colorScheme.onSurface.withValues(
                                        alpha: 0.62,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          PlayPauseButton(
                            width: 22,
                            color: colorScheme.onSurface,
                          ),
                          IconButton(
                            onPressed: () =>
                                context.read<PlayerBloc>().add(PlayerNext()),
                            icon: const Icon(Icons.skip_next_rounded),
                            iconSize: 24,
                            tooltip: AppLocalizations.of(context).tr('next'),
                            visualDensity: VisualDensity.compact,
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(
                              context,
                            ).pushNamed(AppRouter.queueRoute),
                            icon: const Icon(Icons.queue_music_rounded),
                            iconSize: 21,
                            tooltip:
                                AppLocalizations.of(context).tr('playQueue'),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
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
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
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
                    child: Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          height: isDragging ? 4.5 : 2.5,
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: colorScheme.onSurface.withValues(
                              alpha: 0.10,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              colorScheme.primary,
                            ),
                          ),
                        ),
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
