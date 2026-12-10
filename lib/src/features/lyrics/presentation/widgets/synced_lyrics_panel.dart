import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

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
  final _scrollController = ScrollController();
  List<GlobalKey> _lineKeys = const [];
  int _lastActiveIndex = -1;
  bool _userScrolling = false;
  Timer? _userScrollCooldownTimer;

  @override
  void didUpdateWidget(covariant SyncedLyricsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.lines != widget.lines ||
        oldWidget.offsetMs != widget.offsetMs) {
      _lastActiveIndex = -1;
    }
  }

  @override
  void dispose() {
    _userScrollCooldownTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  int _activeIndexFor(Duration position) {
    if (widget.lines.isEmpty) return -1;
    final effective = position + Duration(milliseconds: widget.offsetMs);
    return LrcParser.activeLineIndex(
      widget.lines,
      effective.isNegative ? Duration.zero : effective,
    );
  }

  void _syncLineKeys(int count) {
    if (_lineKeys.length == count) return;
    _lineKeys = List<GlobalKey>.generate(count, (_) => GlobalKey());
  }

  void _pauseAutoScrollForUser() {
    _userScrollCooldownTimer?.cancel();
    if (!_userScrolling) {
      setState(() => _userScrolling = true);
    }
    _userScrollCooldownTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _userScrolling) {
        setState(() {
          _userScrolling = false;
          _lastActiveIndex = -1;
        });
        final activeIndex = _activeIndexFor(
          context.read<PlayerBloc>().state.position,
        );
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _scrollToActive(activeIndex),
        );
      }
    });
  }

  void _resumeAutoScroll(int activeIdx) {
    _userScrollCooldownTimer?.cancel();
    setState(() {
      _userScrolling = false;
      _lastActiveIndex = -1;
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToActive(activeIdx),
    );
  }

  void _scrollToActive(int index) {
    if (!mounted ||
        _userScrolling ||
        index < 0 ||
        index == _lastActiveIndex ||
        index >= _lineKeys.length ||
        !_scrollController.hasClients) {
      return;
    }
    final targetContext = _lineKeys[index].currentContext;
    if (targetContext == null) return;
    _lastActiveIndex = index;
    unawaited(
      Scrollable.ensureVisible(
        targetContext,
        alignment: 0.34,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  Widget _buildEdgeFade({required Widget child}) {
    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.white,
          Colors.white,
          Colors.transparent,
        ],
        stops: [0.0, 0.1, 0.88, 1.0],
      ).createShader(bounds),
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (previous, current) =>
          _activeIndexFor(previous.position) !=
          _activeIndexFor(current.position),
      builder: (context, playerState) {
        final activeIdx = _activeIndexFor(playerState.position);
        _syncLineKeys(widget.lines.length);
        if (activeIdx != _lastActiveIndex) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _scrollToActive(activeIdx),
          );
        }

        return Stack(
          alignment: Alignment.bottomCenter,
          children: [
            _buildEdgeFade(
              child: NotificationListener<UserScrollNotification>(
                onNotification: (notification) {
                  if (notification.direction != ScrollDirection.idle) {
                    _pauseAutoScrollForUser();
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 96),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: List<Widget>.generate(widget.lines.length, (
                      index,
                    ) {
                      final line = widget.lines[index];
                      final isActive = index == activeIdx;
                      return InkWell(
                        key: _lineKeys[index],
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _userScrollCooldownTimer?.cancel();
                          if (_userScrolling) {
                            setState(() => _userScrolling = false);
                          }
                          final targetSeek =
                              line.timestamp -
                              Duration(milliseconds: widget.offsetMs);
                          context.read<PlayerBloc>().add(
                            PlayerSeek(
                              targetSeek.isNegative
                                  ? Duration.zero
                                  : targetSeek,
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 11,
                          ),
                          child: AnimatedScale(
                            scale: isActive ? 1.03 : 0.96,
                            alignment: widget.centered
                                ? Alignment.center
                                : Alignment.centerLeft,
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            child: AnimatedDefaultTextStyle(
                              duration: MediaQuery.disableAnimationsOf(context)
                                  ? Duration.zero
                                  : const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              style: TextStyle(
                                fontSize: 19.5 * widget.fontScale,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                height: 1.32,
                                color: isActive
                                    ? colorScheme.onSurface
                                    : colorScheme.onSurface.withValues(
                                        alpha: 0.35,
                                      ),
                              ),
                              child: SizedBox(
                                width: double.infinity,
                                child: Text(
                                  line.text,
                                  textAlign: widget.centered
                                      ? TextAlign.center
                                      : TextAlign.start,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
            if (_userScrolling && activeIdx >= 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FilledButton.tonalIcon(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    _resumeAutoScroll(activeIdx);
                  },
                  icon: const Icon(Icons.my_location_rounded, size: 16),
                  label: Text(l10n.tr('backToCurrentLine')),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
