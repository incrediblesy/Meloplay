import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

class SyncedLyricsPanel extends StatefulWidget {
  const SyncedLyricsPanel({
    required this.lines,
    required this.offsetMs,
    required this.fontScale,
    required this.centered,
    super.key,
  });

  final List<LrcLine> lines;
  final int offsetMs;
  final double fontScale;
  final bool centered;

  @override
  State<SyncedLyricsPanel> createState() => _SyncedLyricsPanelState();
}

class _SyncedLyricsPanelState extends State<SyncedLyricsPanel> {
  static const _listPadding = EdgeInsets.fromLTRB(
    AppSpacing.lgSm,
    AppSpacing.xxl,
    AppSpacing.lgSm,
    AppSpacing.huge,
  );
  static const _linePadding = EdgeInsets.symmetric(
    horizontal: AppSpacing.xsSm,
    vertical: AppSpacing.smMd,
  );

  final _scrollController = ScrollController();
  _LyricExtents? _extents;
  int _activeIndex = -1;
  double? _destination;
  bool _followQueued = false;
  bool _manualScroll = false;
  Timer? _manualCooldown;
  int? _pendingSeekIndex;
  Timer? _seekTimeout;

  int _activeIndexFor(Duration position) {
    final effective = position + Duration(milliseconds: widget.offsetMs);
    return LrcParser.activeLineIndex(
      widget.lines,
      effective.isNegative ? Duration.zero : effective,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _activeIndex = _activeIndexFor(context.read<PlayerBloc>().state.position);
    _destination = null;
    _scheduleFollow();
  }

  @override
  void didUpdateWidget(covariant SyncedLyricsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.lines, widget.lines) ||
        oldWidget.offsetMs != widget.offsetMs ||
        oldWidget.fontScale != widget.fontScale) {
      _activeIndex = _activeIndexFor(context.read<PlayerBloc>().state.position);
      _clearPendingSeek();
      _destination = null;
      _scheduleFollow();
    }
  }

  @override
  void dispose() {
    _manualCooldown?.cancel();
    _seekTimeout?.cancel();
    _extents?.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleFollow() {
    if (_followQueued || _manualScroll || _pendingSeekIndex != null) return;
    _followQueued = true;
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      _followQueued = false;
      if (mounted) _followActiveLine();
    });
    binding.ensureVisualUpdate();
  }

  void _followActiveLine() {
    final extents = _extents;
    final index = _activeIndex;
    if (_manualScroll ||
        _pendingSeekIndex != null ||
        extents == null ||
        index >= widget.lines.length ||
        !_scrollController.hasClients) {
      return;
    }
    final position = _scrollController.position;
    if (!position.hasContentDimensions) return;
    final desired = index < 0
        ? 0.0
        : _listPadding.top +
              extents.offsetOf(index) -
              (position.viewportDimension - extents.extentOf(index)) * 0.34;
    final target = desired.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (_destination == target) return;
    _destination = target;

    final distance = (target - position.pixels).abs();
    if (distance < 0.5 ||
        distance > position.viewportDimension * 1.5 ||
        MediaQuery.disableAnimationsOf(context)) {
      // Jump also stops an animation headed toward an obsolete target.
      _scrollController.jumpTo(target);
    } else {
      unawaited(
        _scrollController.animateTo(
          target,
          duration: AppMotion.standardOf(context),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  void _pauseFollow() {
    _manualCooldown?.cancel();
    if (!_manualScroll) setState(() => _manualScroll = true);
  }

  void _resumeFollow() {
    _manualCooldown?.cancel();
    if (!_manualScroll) return;
    setState(() => _manualScroll = false);
    _destination = null;
    _scheduleFollow();
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if ((notification is ScrollStartNotification &&
            notification.dragDetails != null) ||
        (notification is UserScrollNotification &&
            notification.direction != ScrollDirection.idle)) {
      _pauseFollow();
    } else if (_manualScroll && notification is ScrollEndNotification) {
      _manualCooldown?.cancel();
      _manualCooldown = Timer(const Duration(seconds: 4), _resumeFollow);
    }
    return false;
  }

  void _clearPendingSeek() {
    _seekTimeout?.cancel();
    _pendingSeekIndex = null;
  }

  void _seekToLine(int index) {
    HapticFeedback.selectionClick();
    _manualCooldown?.cancel();
    _clearPendingSeek();
    setState(() => _manualScroll = false);
    _destination = null;
    if (index != _activeIndex) {
      _pendingSeekIndex = index;
      _seekTimeout = Timer(const Duration(milliseconds: 500), () {
        _clearPendingSeek();
        _scheduleFollow();
      });
    }
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(_scrollController.offset);
    }
    final target =
        widget.lines[index].timestamp - Duration(milliseconds: widget.offsetMs);
    context.read<PlayerBloc>().add(
      PlayerSeek(target.isNegative ? Duration.zero : target),
    );
    _scheduleFollow();
  }

  void _onPosition(Duration position) {
    final index = _activeIndexFor(position);
    if (index == _pendingSeekIndex) _clearPendingSeek();
    if (index != _activeIndex) setState(() => _activeIndex = index);
    _scheduleFollow();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = DefaultTextStyle.of(context).style.copyWith(
      fontSize: AppSizing.font20 * widget.fontScale,
      fontWeight: MediaQuery.boldTextOf(context)
          ? FontWeight.bold
          : FontWeight.w500,
      height: AppSizing.lineHeightSnug,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final locale = Localizations.maybeLocaleOf(context);
    final heightBehavior = DefaultTextStyle.of(context).textHeightBehavior;
    return BlocListener<PlayerBloc, PlayerState>(
      listenWhen: (previous, current) =>
          previous.position != current.position &&
          _activeIndexFor(current.position) != _activeIndex,
      listener: (_, state) => _onPosition(state.position),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.max(
            0.0,
            constraints.maxWidth -
                _listPadding.horizontal -
                _linePadding.horizontal,
          );
          final previous = _extents;
          if (previous == null ||
              !previous.matches(
                widget.lines,
                width,
                style,
                scaler,
                direction,
                locale,
                heightBehavior,
              )) {
            previous?.dispose();
            _extents = _LyricExtents(
              widget.lines,
              width,
              style,
              scaler,
              direction,
              locale,
              heightBehavior,
            );
            _destination = null;
          }
          final extents = _extents!;
          return Stack(
            alignment: Alignment.bottomCenter,
            children: [
              NotificationListener<ScrollMetricsNotification>(
                onNotification: (notification) {
                  if (notification.depth == 0) _scheduleFollow();
                  return false;
                },
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScroll,
                  child: ListView.builder(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: _listPadding,
                    itemCount: widget.lines.length,
                    itemExtentBuilder: (index, _) => index < widget.lines.length
                        ? extents.extentOf(index)
                        : null,
                    itemBuilder: (context, index) {
                      final line = widget.lines[index];
                      final active = index == _activeIndex;
                      return Semantics(
                        selected: active,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          onTap: () => _seekToLine(index),
                          child: Padding(
                            padding: _linePadding,
                            child: Align(
                              alignment: widget.centered
                                  ? Alignment.topCenter
                                  : AlignmentDirectional.topStart,
                              child: Text(
                                line.text,
                                textAlign: widget.centered
                                    ? TextAlign.center
                                    : TextAlign.start,
                                textScaler: scaler,
                                textHeightBehavior: heightBehavior,
                                style: style.copyWith(
                                  color: active
                                      ? colors.onSurface
                                      : colors.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (_manualScroll && _activeIndex >= 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.smMd),
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      _resumeFollow();
                    },
                    icon: const Icon(
                      Icons.my_location_rounded,
                      size: AppSizing.size16,
                    ),
                    label: Text(
                      AppLocalizations.of(context).tr('backToCurrentLine'),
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

/// Cache text measurements, rather than laying out offscreen lyric widgets.
/// The same style is used for both selected and unselected lines.
class _LyricExtents {
  _LyricExtents(
    this.lines,
    this.width,
    this.style,
    this.scaler,
    this.direction,
    this.locale,
    this.heightBehavior,
  ) : _painter = TextPainter(
        textDirection: direction,
        textScaler: scaler,
        locale: locale,
        textHeightBehavior: heightBehavior,
      );

  final List<LrcLine> lines;
  final double width;
  final TextStyle style;
  final TextScaler scaler;
  final TextDirection direction;
  final Locale? locale;
  final TextHeightBehavior? heightBehavior;
  final TextPainter _painter;
  final List<double> _offsets = [0];

  bool matches(
    List<LrcLine> lines,
    double width,
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
    Locale? locale,
    TextHeightBehavior? heightBehavior,
  ) =>
      identical(this.lines, lines) &&
      this.width == width &&
      this.style == style &&
      this.scaler == scaler &&
      this.direction == direction &&
      this.locale == locale &&
      this.heightBehavior == heightBehavior;

  double offsetOf(int index) {
    while (_offsets.length <= index) {
      final line = lines[_offsets.length - 1];
      _painter.text = TextSpan(text: line.text, style: style);
      _painter.layout(maxWidth: width);
      _offsets.add(
        _offsets.last +
            math.max(26.0, _painter.height) +
            _SyncedLyricsPanelState._linePadding.vertical,
      );
    }
    return _offsets[index];
  }

  double extentOf(int index) => offsetOf(index + 1) - _offsets[index];

  void dispose() => _painter.dispose();
}
