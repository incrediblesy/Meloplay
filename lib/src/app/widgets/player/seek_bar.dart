import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';

class SeekBar extends StatefulWidget {
  const SeekBar({super.key, this.player, this.compact = false});

  /// State and commands are provided by PlayerBloc.
  final MusicPlayer? player;
  final bool compact;

  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  double? _scrub;
  double? _pending;
  Timer? _pendingTimer;
  bool _showRemaining = false;

  @override
  void initState() {
    super.initState();
    final preferences = AppScope.maybe<AppPreferences>(context);
    if (preferences != null) {
      _showRemaining = preferences.getOrDefault<bool>(
        PreferenceKey.seekBarShowRemaining,
        false,
      );
    }
  }

  @override
  void dispose() {
    _pendingTimer?.cancel();
    super.dispose();
  }

  void _toggleRemaining() {
    HapticFeedback.selectionClick();
    setState(() => _showRemaining = !_showRemaining);
    final preferences = AppScope.maybe<AppPreferences>(context);
    if (preferences != null) {
      unawaited(
        preferences.set(PreferenceKey.seekBarShowRemaining, _showRemaining),
      );
    }
  }

  void _seek(double value) {
    _pendingTimer?.cancel();
    setState(() {
      _scrub = null;
      _pending = value;
    });
    context.read<PlayerBloc>().add(
      PlayerSeek(Duration(milliseconds: value.round())),
    );
    _pendingTimer = Timer(const Duration(milliseconds: 450), () {
      if (mounted) setState(() => _pending = null);
    });
  }

  static String _format(Duration duration) {
    final safe = duration.isNegative ? Duration.zero : duration;
    final minutes = safe.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = safe.inSeconds.remainder(60).toString().padLeft(2, '0');
    return safe.inHours > 0
        ? '${safe.inHours}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: BlocListener<PlayerBloc, PlayerState>(
      listenWhen: (previous, current) =>
          previous.currentSong?.id != current.currentSong?.id ||
          previous.currentIndex != current.currentIndex ||
          (_pending != null &&
              previous.position != current.position &&
              (current.position.inMilliseconds - _pending!).abs() < 1200),
      listener: (_, _) {
        _pendingTimer?.cancel();
        setState(() {
          _scrub = null;
          _pending = null;
        });
      },
      child:
          BlocSelector<
            PlayerBloc,
            PlayerState,
            ({Duration position, Duration duration})
          >(
            selector: (state) =>
                (position: state.position, duration: state.duration),
            builder: (context, progress) {
              final theme = Theme.of(context);
              final colors = theme.colorScheme;
              final l10n = AppLocalizations.of(context);
              final total = progress.duration.inMilliseconds.toDouble();
              final seekable = total > 0;
              final value = seekable
                  ? (_scrub ??
                            _pending ??
                            progress.position.inMilliseconds.toDouble())
                        .clamp(0.0, total)
                        .toDouble()
                  : 0.0;
              final position = Duration(milliseconds: value.round());
              final slider = SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: widget.compact ? 2 : 3.5,
                  padding: widget.compact
                      ? const EdgeInsets.symmetric(horizontal: AppSpacing.sm)
                      : const EdgeInsets.fromLTRB(
                          AppSpacing.xsSm,
                          AppSpacing.smMd,
                          AppSpacing.xsSm,
                          0,
                        ),
                  activeTrackColor: widget.compact
                      ? SliderTheme.of(context).activeTrackColor
                      : colors.primary,
                  inactiveTrackColor: widget.compact
                      ? colors.outlineVariant
                      : colors.onSurface.withValues(alpha: 0.16),
                  thumbShape: widget.compact
                      ? SliderComponentShape.noThumb
                      : const RoundSliderThumbShape(enabledThumbRadius: 6),
                  overlayShape: widget.compact
                      ? SliderComponentShape.noOverlay
                      : null,
                ),
                child: Semantics(
                  label: l10n.tr('playbackProgress'),
                  child: Slider(
                    value: value,
                    max: seekable ? total : 1,
                    semanticFormatterCallback: (value) =>
                        _format(Duration(milliseconds: value.round())),
                    onChanged: seekable
                        ? (value) => setState(() => _scrub = value)
                        : null,
                    onChangeEnd: seekable ? _seek : null,
                  ),
                ),
              );
              if (widget.compact) return slider;
              final timeStyle = theme.textTheme.labelMedium?.copyWith(
                fontSize: AppSizing.font12,
                fontWeight: FontWeight.w500,
                color: colors.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              );
              final endLabel = !seekable
                  ? '--:--'
                  : _showRemaining
                  ? '-${_format(progress.duration - position)}'
                  : _format(progress.duration);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: AppSpacing.xxl, child: slider),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xsSm,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(
                              top: AppSpacing.xsSm,
                            ),
                            child: Text(_format(position), style: timeStyle),
                          ),
                        ),
                        Flexible(
                          child: Semantics(
                            button: true,
                            label: l10n.tr('toggleRemainingTime'),
                            child: InkWell(
                              onTap: seekable ? _toggleRemaining : null,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                child: Align(
                                  alignment: AlignmentDirectional.topEnd,
                                  widthFactor: 1,
                                  heightFactor: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      top: AppSpacing.xsSm,
                                    ),
                                    child: Text(endLabel, style: timeStyle),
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
              );
            },
          ),
    ),
  );
}
