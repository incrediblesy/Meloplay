import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/services/music_player.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class SeekBar extends StatefulWidget {
  const SeekBar({super.key, this.player});

  /// Kept optional for backwards compatibility; state is driven by [PlayerBloc].
  final MusicPlayer? player;

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _dragValueMs;

  String _format(Duration d) {
    final mins = d.inMinutes.toString().padLeft(2, '0');
    final secs = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return RepaintBoundary(
      child: BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.position != curr.position || prev.duration != curr.duration,
      builder: (context, state) {
        final duration = state.duration;
        final position = state.position > duration ? duration : state.position;
        final maxMs = duration.inMilliseconds.toDouble();
        final currentMs = _dragValueMs ?? position.inMilliseconds.toDouble();
        final valueMs = maxMs > 0 ? currentMs.clamp(0.0, maxMs) : 0.0;
        final displayPos = Duration(milliseconds: valueMs.round());

        return Column(
          children: [
            AnimatedOpacity(
              opacity: _dragValueMs != null ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 140),
              child: Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _format(displayPos),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
              ),
              child: Slider(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                value: valueMs,
                min: 0,
                max: maxMs > 0 ? maxMs : 1.0,
                onChangeStart: maxMs > 0
                    ? (value) {
                        HapticFeedback.selectionClick();
                        setState(() => _dragValueMs = value);
                      }
                    : null,
                onChanged: maxMs > 0
                    ? (value) {
                        setState(() => _dragValueMs = value);
                      }
                    : null,
                onChangeEnd: maxMs > 0
                    ? (value) {
                        context.read<PlayerBloc>().add(
                          PlayerSeek(Duration(milliseconds: value.toInt())),
                        );
                        setState(() => _dragValueMs = null);
                      }
                    : null,
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _format(displayPos),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                  Text(
                    _format(duration),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
      ),
    );
  }
}
