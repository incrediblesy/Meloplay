import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_lyrics_view.dart';

/// Main center stage of [PlayerPage]: switches smoothly between the interactive
/// swipe-to-skip album artwork and the immersive synced [PlayerLyricsView].
class PlayerArtworkStage extends StatefulWidget {
  const PlayerArtworkStage({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.showLyrics,
    required this.isLandscape,
    required this.ambientColor,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool showLyrics;
  final bool isLandscape;
  final Color? ambientColor;

  @override
  State<PlayerArtworkStage> createState() => _PlayerArtworkStageState();
}

class _PlayerArtworkStageState extends State<PlayerArtworkStage> {
  double _dragX = 0;
  bool _crossedSkipThreshold = false;

  @override
  void didUpdateWidget(covariant PlayerArtworkStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaItem.id != widget.mediaItem.id && _dragX != 0) {
      _dragX = 0;
      _crossedSkipThreshold = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final showingLyrics = widget.showLyrics && widget.songModel != null;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: showingLyrics
          ? PlayerLyricsView(
              key: const ValueKey('player_lyrics_stage'),
              song: widget.songModel!,
            )
          : Padding(
              key: const ValueKey('player_artwork_stage'),
              padding: widget.isLandscape
                  ? EdgeInsets.zero
                  : const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              child: Center(child: _buildArtwork(context)),
            ),
    );
  }

  Widget _buildArtwork(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final artSize = constraints.biggest.shortestSide.clamp(0.0, 340.0);
        final dragFraction = (_dragX.abs() / 140.0).clamp(0.0, 1.0);
        final dragScale = 1.0 - (dragFraction * 0.06);
        final dragOpacity = 1.0 - (dragFraction * 0.28);

        return GestureDetector(
          onHorizontalDragUpdate: (details) {
            final next = (_dragX + details.delta.dx).clamp(-140.0, 140.0);
            final crossed = next.abs() >= 72;
            if (crossed && !_crossedSkipThreshold) {
              HapticFeedback.selectionClick();
            }
            _crossedSkipThreshold = crossed;
            setState(() {
              _dragX = next;
            });
          },
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0;
            final dx = _dragX;
            _crossedSkipThreshold = false;
            setState(() => _dragX = 0);
            if (v < -240 || dx <= -72) {
              HapticFeedback.selectionClick();
              context.read<PlayerBloc>().add(PlayerNext());
            } else if (v > 240 || dx >= 72) {
              HapticFeedback.selectionClick();
              context.read<PlayerBloc>().add(
                const PlayerPrevious(forceSkip: true),
              );
            }
          },
          onHorizontalDragCancel: () {
            _crossedSkipThreshold = false;
            if (_dragX != 0) setState(() => _dragX = 0);
          },
          child: AnimatedContainer(
            duration: _dragX == 0
                ? const Duration(milliseconds: 220)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            transform: Matrix4.translationValues(_dragX * 0.55, 0, 0),
            child: AnimatedOpacity(
              duration: _dragX == 0
                  ? const Duration(milliseconds: 200)
                  : Duration.zero,
              opacity: dragOpacity,
              child: BlocSelector<PlayerBloc, PlayerState, bool>(
                selector: (state) => state.isPlaying,
                builder: (context, isPlaying) {
                  return AnimatedScale(
                    scale: (isPlaying ? 1.0 : 0.92) * dragScale,
                    duration: _dragX == 0
                        ? const Duration(milliseconds: 300)
                        : Duration.zero,
                    curve: Curves.easeOutCubic,
                    child: Container(
                      width: artSize,
                      height: artSize,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: (widget.ambientColor ?? Colors.black)
                                .withValues(
                                  alpha: isDark
                                      ? (isPlaying ? 0.46 : 0.28)
                                      : 0.20,
                                ),
                            blurRadius: isPlaying ? 34 : 20,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        child: CachedArtwork(
                          key: ValueKey(widget.mediaItem.id),
                          id: int.tryParse(widget.mediaItem.id) ?? 0,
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
            ),
          ),
        );
      },
    );
  }
}
