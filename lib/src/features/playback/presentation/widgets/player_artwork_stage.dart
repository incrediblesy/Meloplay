import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_lyrics_builder.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_style_sheet.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

class PlayerArtworkStage extends StatefulWidget {
  const PlayerArtworkStage({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.showLyrics,
    required this.isLandscape,
    this.style = PlayerStyle.classic,
    this.showCover = true,
    this.lyricsBuilder,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool showLyrics;
  final bool isLandscape;
  final PlayerStyle style;
  final bool showCover;
  final PlayerLyricsBuilder? lyricsBuilder;

  @override
  State<PlayerArtworkStage> createState() => _PlayerArtworkStageState();
}

class _PlayerArtworkStageState extends State<PlayerArtworkStage> {
  double _dragX = 0;
  bool _crossedThreshold = false;

  @override
  void didUpdateWidget(PlayerArtworkStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mediaItem.id != widget.mediaItem.id) {
      _dragX = 0;
      _crossedThreshold = false;
    }
  }

  void _updateDrag(DragUpdateDetails details) {
    final next = (_dragX + details.delta.dx).clamp(-140.0, 140.0);
    final crossed = next.abs() >= 72;
    if (crossed && !_crossedThreshold) HapticFeedback.selectionClick();
    _crossedThreshold = crossed;
    setState(() => _dragX = next);
  }

  void _finishDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final distance = _dragX;
    setState(() {
      _dragX = 0;
      _crossedThreshold = false;
    });
    if (velocity < -240 || distance <= -72) {
      HapticFeedback.selectionClick();
      context.read<PlayerBloc>().add(PlayerNext());
    } else if (velocity > 240 || distance >= 72) {
      HapticFeedback.selectionClick();
      context.read<PlayerBloc>().add(const PlayerPrevious(forceSkip: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.showLyrics &&
        widget.songModel != null &&
        widget.lyricsBuilder != null) {
      return widget.lyricsBuilder!(context, widget.songModel!);
    }
    if (!widget.showCover) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onLongPress: () => showPlayerStyleSheet(context),
        onHorizontalDragUpdate: _updateDrag,
        onHorizontalDragEnd: _finishDrag,
        onHorizontalDragCancel: () {
          if (_dragX != 0) setState(() => _dragX = 0);
          _crossedThreshold = false;
        },
        child: const SizedBox.expand(),
      );
    }
    final reduced = MediaQuery.disableAnimationsOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final style = widget.style;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxSize = switch (style) {
          PlayerStyle.immersive => 380.0,
          PlayerStyle.minimal => 72.0,
          PlayerStyle.classic => widget.isLandscape ? 420.0 : double.infinity,
          PlayerStyle.vinyl => 420.0,
        };
        final size = constraints.biggest.shortestSide.clamp(0.0, maxSize);
        final radius = switch (style) {
          PlayerStyle.immersive => 24.0,
          PlayerStyle.minimal => 11.0,
          _ => 20.0,
        };
        final vinyl = style == PlayerStyle.vinyl;
        final id = int.tryParse(widget.mediaItem.id) ?? 0;
        return Align(
          alignment: widget.isLandscape
              ? Alignment.center
              : Alignment.bottomCenter,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onLongPress: () => showPlayerStyleSheet(context),
            onHorizontalDragUpdate: _updateDrag,
            onHorizontalDragEnd: _finishDrag,
            onHorizontalDragCancel: () {
              if (_dragX != 0) setState(() => _dragX = 0);
              _crossedThreshold = false;
            },
            child: Transform.translate(
              offset: style == PlayerStyle.minimal
                  ? Offset.zero
                  : Offset(_dragX * 0.55, 0),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: vinyl ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: vinyl ? null : BorderRadius.circular(radius),
                  boxShadow: style == PlayerStyle.minimal
                      ? const []
                      : [
                          BoxShadow(
                            color: AppArtworkColors.background.withValues(
                              alpha: dark ? 0.30 : 0.15,
                            ),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                ),
                child: AnimatedSwitcher(
                  duration: reduced || style == PlayerStyle.minimal
                      ? Duration.zero
                      : AppMotion.fast,
                  child: vinyl
                      ? BlocSelector<PlayerBloc, PlayerState, bool>(
                          key: ValueKey(('vinyl', id)),
                          selector: (state) => state.isPlaying,
                          builder: (context, playing) =>
                              _VinylDisc(id: id, size: size, playing: playing),
                        )
                      : CachedArtwork(
                          key: ValueKey(('cover', id, style)),
                          id: id,
                          type: ArtworkKind.audio,
                          size: size,
                          decodeSize: style == PlayerStyle.minimal ? 216 : 720,
                          borderRadius: radius,
                          fit: style == PlayerStyle.classic
                              ? BoxFit.contain
                              : BoxFit.cover,
                        ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _VinylDisc extends StatefulWidget {
  const _VinylDisc({
    required this.id,
    required this.size,
    required this.playing,
  });
  final int id;
  final double size;
  final bool playing;

  @override
  State<_VinylDisc> createState() => _VinylDiscState();
}

class _VinylDiscState extends State<_VinylDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _rotation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );
  bool _visible = false;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _sync());
  }

  void _sync() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (_visible &&
        widget.playing &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed)) {
      if (!_rotation.isAnimating) _rotation.repeat();
    } else if (_rotation.isAnimating) {
      _rotation.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
    _sync();
  }

  @override
  void didUpdateWidget(_VinylDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final label = size * 0.56;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          RotationTransition(
            turns: _rotation,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  colors: [
                    Color(0xFF1F1F24),
                    Color(0xFF111115),
                    Color(0xFF1A1A20),
                    Color(0xFF0A0A0D),
                  ],
                  stops: [0, 0.52, 0.78, 1],
                ),
                border: Border.all(
                  color: AppArtworkColors.highlight(0.14),
                  width: AppSizing.strokeMedium,
                ),
              ),
              child: CustomPaint(
                painter: const _VinylGroovesPainter(innerFraction: 0.56),
                child: Center(
                  child: CachedArtwork(
                    id: widget.id,
                    type: ArtworkKind.audio,
                    size: label,
                    decodeSize: 512,
                    borderRadius: label / 2,
                  ),
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: Container(
              width: size * 0.07,
              height: size * 0.07,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Theme.of(context).scaffoldBackgroundColor,
                border: Border.all(
                  color: AppArtworkColors.highlight(0.34),
                  width: AppSizing.strokeThick,
                ),
              ),
            ),
          ),
          if (size >= 160)
            Positioned(
              top: -4,
              right: -6,
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: widget.playing ? 0 : -0.4,
                  alignment: const Alignment(0.65, -0.78),
                  child: CustomPaint(
                    size: Size(size * 0.30, size * 0.48),
                    painter: _VinylTonearmPainter(
                      accentColor: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _VinylGroovesPainter extends CustomPainter {
  const _VinylGroovesPainter({required this.innerFraction});

  final double innerFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.shortestSide / 2;
    final startR = maxR * (innerFraction + 0.05);
    final endR = maxR - 4;
    if (endR <= startR) return;

    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.75;

    const ringCount = 10;
    final step = (endR - startR) / ringCount;
    for (var i = 0; i < ringCount; i++) {
      final r = startR + step * i;
      groovePaint.color = AppArtworkColors.foreground.withValues(
        alpha: i.isEven ? 0.065 : 0.032,
      );
      canvas.drawCircle(center, r, groovePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VinylGroovesPainter oldDelegate) =>
      oldDelegate.innerFraction != innerFraction;
}

class _VinylTonearmPainter extends CustomPainter {
  const _VinylTonearmPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final pivot = Offset(size.width * 0.78, size.height * 0.12);
    final elbow = Offset(size.width * 0.62, size.height * 0.66);
    final stylus = Offset(size.width * 0.34, size.height * 0.88);

    // Subtle drop shadow
    final shadowPaint = Paint()
      ..color = AppArtworkColors.scrim(0.35)
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final armPath = Path()
      ..moveTo(pivot.dx, pivot.dy)
      ..lineTo(elbow.dx, elbow.dy)
      ..lineTo(stylus.dx, stylus.dy);
    canvas.drawPath(armPath.shift(const Offset(0, 2)), shadowPaint);

    // Metallic arm shaft
    final armPaint = Paint()
      ..color = const Color(0xFFD6D8DF)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    canvas.drawPath(armPath, armPaint);

    // Pivot base housing
    canvas.drawCircle(pivot, 10, Paint()..color = const Color(0xFF2B2D36));
    canvas.drawCircle(
      pivot,
      10,
      Paint()
        ..color = AppArtworkColors.highlight(0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(pivot, 4, Paint()..color = accentColor);

    // Cartridge headshell at stylus tip
    final headPaint = Paint()
      ..color = const Color(0xFF23252E)
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset.lerp(elbow, stylus, 0.76)!, stylus, headPaint);
  }

  @override
  bool shouldRepaint(covariant _VinylTonearmPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}
