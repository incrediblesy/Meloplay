import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/audio/music_player.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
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
  double? _pendingSeekMs;
  Timer? _pendingSeekTimer;
  bool _showRemaining = false;

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<AppStorage>()) {
      _showRemaining = sl<AppStorage>().getValue<bool>(
        HiveBox.seekBarShowRemainingKey,
        defaultValue: false,
      );
    }
  }

  void _toggleRemaining() {
    HapticFeedback.selectionClick();
    final next = !_showRemaining;
    setState(() => _showRemaining = next);
    if (sl.isRegistered<AppStorage>()) {
      unawaited(
        sl<AppStorage>().setValue(HiveBox.seekBarShowRemainingKey, next),
      );
    }
  }

  @override
  void dispose() {
    _pendingSeekTimer?.cancel();
    super.dispose();
  }

  String _format(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final hours = safe.inHours;
    final mins = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mins:$secs';
    }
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
          final position = state.position > duration
              ? duration
              : state.position;
          final maxMs = duration.inMilliseconds.toDouble();
          final liveMs = position.inMilliseconds.toDouble();
          if (_pendingSeekMs != null &&
              (liveMs - _pendingSeekMs!).abs() < 1200) {
            _pendingSeekMs = null;
            _pendingSeekTimer?.cancel();
          }
          final currentMs = _dragValueMs ?? _pendingSeekMs ?? liveMs;
          final valueMs = maxMs > 0 ? currentMs.clamp(0.0, maxMs) : 0.0;
          final displayPos = Duration(milliseconds: valueMs.round());
          final isDragging = _dragValueMs != null;
          final remaining = duration - displayPos;

          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: isDragging ? 5.0 : 3.5,
                      activeTrackColor: colorScheme.primary,
                      inactiveTrackColor: colorScheme.onSurface.withValues(
                        alpha: 0.16,
                      ),
                      thumbColor: colorScheme.primary,
                      thumbShape: RoundSliderThumbShape(
                        enabledThumbRadius: isDragging ? 8.5 : 5.5,
                      ),
                      overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 16,
                      ),
                    ),
                    child: Slider(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      value: valueMs,
                      min: 0,
                      max: maxMs > 0 ? maxMs : 1.0,
                      onChangeStart: maxMs > 0
                          ? (value) {
                              HapticFeedback.selectionClick();
                              _pendingSeekTimer?.cancel();
                              setState(() {
                                _pendingSeekMs = null;
                                _dragValueMs = value;
                              });
                            }
                          : null,
                      onChanged: maxMs > 0
                          ? (value) {
                              setState(() => _dragValueMs = value);
                            }
                          : null,
                      onChangeEnd: maxMs > 0
                          ? (value) {
                              _pendingSeekTimer?.cancel();
                              setState(() {
                                _dragValueMs = null;
                                _pendingSeekMs = value;
                              });
                              _pendingSeekTimer = Timer(
                                const Duration(milliseconds: 450),
                                () {
                                  if (mounted && _pendingSeekMs != null) {
                                    setState(() => _pendingSeekMs = null);
                                  }
                                },
                              );
                              context.read<PlayerBloc>().add(
                                PlayerSeek(
                                  Duration(milliseconds: value.toInt()),
                                ),
                              );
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
                        AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 140),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isDragging
                                ? FontWeight.w700
                                : FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: isDragging
                                ? colorScheme.primary
                                : colorScheme.onSurface.withValues(alpha: 0.65),
                          ),
                          child: Text(_format(displayPos)),
                        ),
                        Semantics(
                          button: true,
                          label: AppLocalizations.of(context)
                              .tr('toggleRemainingTime'),
                          value: _showRemaining
                              ? '-${_format(remaining)}'
                              : _format(duration),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: maxMs > 0 ? _toggleRemaining : null,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 36,
                              ),
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: Text(
                                    maxMs <= 0
                                        ? '--:--'
                                        : (_showRemaining
                                              ? '-${_format(remaining)}'
                                              : _format(duration)),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: colorScheme.onSurface.withValues(
                                        alpha: 0.65,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                top: -28,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: isDragging ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 140),
                    child: Container(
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
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
