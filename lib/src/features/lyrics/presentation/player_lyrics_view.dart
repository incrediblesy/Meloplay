import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/lyrics/presentation/lyrics_editor_sheet.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Immersive in-player lyrics canvas displayed over [PlayerPage]'s ambient
/// gradient with soft top/bottom edge fades, auto-scrolling synced lines,
/// tap-to-seek, and automatic reload on track changes.
class PlayerLyricsView extends StatefulWidget {
  const PlayerLyricsView({super.key, required this.song});

  final SongModel song;

  @override
  State<PlayerLyricsView> createState() => _PlayerLyricsViewState();
}

class _PlayerLyricsViewState extends State<PlayerLyricsView> {
  final ScrollController _scrollController = ScrollController();
  final OnlineLyricsService _onlineService = OnlineLyricsService();
  late final LyricsResolver _resolver;

  List<LrcLine> _lines = const [];
  List<GlobalKey> _lineKeys = const [];
  String? _plainLyrics;
  String? _sourceKey;
  LyricsSourceType _sourceType = LyricsSourceType.none;
  bool _isInstrumental = false;
  bool _isLoading = true;
  bool _isFetchingOnline = false;
  String? _errorMessage;
  int _lastActiveIndex = -1;
  int _loadEpoch = 0;
  int _offsetMs = 0;
  double _fontScale = 1.0;
  bool _centered = false;
  bool _userScrolling = false;
  Timer? _userScrollCooldownTimer;

  String get _offsetStorageKey =>
      '${HiveBox.lyricsOffsetPrefix}${widget.song.id}';

  int _activeIndexFor(Duration position) {
    if (_lines.isEmpty) return -1;
    final effective = position + Duration(milliseconds: _offsetMs);
    return LrcParser.activeLineIndex(
      _lines,
      effective.isNegative ? Duration.zero : effective,
    );
  }

  @override
  void initState() {
    super.initState();
    final storage = sl.isRegistered<AppStorage>() ? sl<AppStorage>() : null;
    _resolver = LyricsResolver(storage: storage, onlineService: _onlineService);
    if (storage != null) {
      _fontScale = storage
          .getValue<double>(HiveBox.lyricsFontScaleKey, defaultValue: 1.0)
          .clamp(0.85, 1.35);
      _centered = storage.getValue<bool>(
        HiveBox.lyricsCenteredKey,
        defaultValue: false,
      );
    }
    _loadLyrics();
  }

  void _cycleFontScale() {
    final next = _fontScale < 0.95 ? 1.0 : (_fontScale < 1.15 ? 1.22 : 0.88);
    setState(() => _fontScale = next);
    if (sl.isRegistered<AppStorage>()) {
      unawaited(sl<AppStorage>().setValue(HiveBox.lyricsFontScaleKey, next));
    }
  }

  void _toggleAlignment() {
    final next = !_centered;
    setState(() => _centered = next);
    if (sl.isRegistered<AppStorage>()) {
      unawaited(sl<AppStorage>().setValue(HiveBox.lyricsCenteredKey, next));
    }
  }

  Future<void> _shareLyricsExcerpt() async {
    final text = _lines.isNotEmpty
        ? _lines.take(8).map((l) => l.text).join('\n')
        : (_plainLyrics ?? '').split('\n').take(8).join('\n').trim();
    if (text.isEmpty) return;
    final header = '${widget.song.title} — ${widget.song.artist ?? ''}'.trim();
    try {
      await SharePlus.instance.share(
        ShareParams(text: '$text\n\n$header', subject: widget.song.title),
      );
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant PlayerLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id) {
      _userScrollCooldownTimer?.cancel();
      _userScrolling = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.jumpTo(0);
        }
      });
      _loadLyrics();
    }
  }

  @override
  void dispose() {
    _userScrollCooldownTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadLyrics({bool forceOnline = false}) async {
    final epoch = ++_loadEpoch;
    final song = widget.song;

    final savedOffset = sl.isRegistered<AppStorage>()
        ? sl<AppStorage>().getValue<int>(_offsetStorageKey, defaultValue: 0)
        : 0;

    setState(() {
      _isLoading = true;
      _isFetchingOnline =
          forceOnline && _resolver.getPolicy() != OnlineLyricsPolicy.off;
      _errorMessage = null;
      _lastActiveIndex = -1;
      _offsetMs = savedOffset.clamp(-10000, 10000);
    });

    final resolution = await _resolver.resolve(song, forceOnline: forceOnline);
    if (!mounted || epoch != _loadEpoch) return;

    setState(() {
      _lines = resolution.lines;
      _plainLyrics = resolution.plainText;
      _sourceType = resolution.sourceType;
      _sourceKey = resolution.sourceLocalizationKey;
      _isInstrumental = resolution.isInstrumental;
      _errorMessage = resolution.errorMessage;
      _isLoading = false;
      _isFetchingOnline = false;
    });
  }

  Future<void> _resetUserOverride() async {
    await _resolver.clearUserOverride(widget.song.id);
    if (!mounted) return;
    await _loadLyrics();
  }

  Future<void> _searchCandidatesAndPick() async {
    if (_resolver.getPolicy() == OnlineLyricsPolicy.off) return;
    final epoch = ++_loadEpoch;
    final song = widget.song;
    setState(() {
      _isLoading = true;
      _isFetchingOnline = true;
      _errorMessage = null;
    });
    try {
      final candidates = await _onlineService.searchCandidates(
        title: song.title,
        artist: song.artist,
        album: song.album,
        durationMs: song.duration,
      );
      if (!mounted || epoch != _loadEpoch) return;
      if (candidates.isEmpty) {
        setState(() {
          _lines = const [];
          _plainLyrics = null;
          _sourceType = LyricsSourceType.none;
          _sourceKey = null;
          _isInstrumental = false;
          _isLoading = false;
          _isFetchingOnline = false;
        });
        return;
      }
      if (candidates.length == 1) {
        final applied = await _resolver.applySelectedCandidate(
          song.id,
          candidates.first.result,
        );
        if (!mounted || epoch != _loadEpoch) return;
        setState(() {
          _lines = applied.lines;
          _plainLyrics = applied.plainText;
          _sourceType = applied.sourceType;
          _sourceKey = applied.sourceLocalizationKey;
          _isInstrumental = applied.isInstrumental;
          _isLoading = false;
          _isFetchingOnline = false;
        });
        return;
      }

      setState(() {
        _isLoading = false;
        _isFetchingOnline = false;
      });
      final l10n = AppLocalizations.of(context);
      final chosen = await showAppBottomSheet<OnlineLyricsResult>(
        context: context,
        title: l10n.tr('selectLyricsMatch'),
        subtitle: song.title,
        builder: (sheetCtx) => ListView.separated(
          shrinkWrap: true,
          itemCount: candidates.length.clamp(0, 8),
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (_, idx) {
            final cand = candidates[idx].result;
            final typeLabel = cand.hasSynced
                ? l10n.tr('syncedLyrics')
                : (cand.instrumental
                      ? l10n.tr('instrumentalTrack')
                      : l10n.tr('unsyncedLyrics'));
            final durText = cand.durationSeconds != null
                ? ' · ${cand.durationSeconds! ~/ 60}:${(cand.durationSeconds! % 60).toString().padLeft(2, '0')}'
                : '';
            return ListTile(
              title: Text(cand.trackName ?? song.title),
              subtitle: Text(
                '${cand.artistName ?? song.artist ?? ''} · $typeLabel$durText',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.of(sheetCtx).pop(cand),
            );
          },
        ),
      );
      if (chosen == null || !mounted || epoch != _loadEpoch) return;
      final applied = await _resolver.applySelectedCandidate(song.id, chosen);
      if (!mounted || epoch != _loadEpoch) return;
      setState(() {
        _lines = applied.lines;
        _plainLyrics = applied.plainText;
        _sourceType = applied.sourceType;
        _sourceKey = applied.sourceLocalizationKey;
        _isInstrumental = applied.isInstrumental;
        _errorMessage = null;
      });
    } on OnlineLyricsException catch (e) {
      if (!mounted || epoch != _loadEpoch) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
        _isFetchingOnline = false;
      });
    }
  }

  Future<void> _openEditorSheet() async {
    final l10n = AppLocalizations.of(context);
    final targetSongId = widget.song.id;
    final initialText =
        _plainLyrics ??
        _lines
            .map(
              (l) =>
                  '[${l.timestamp.inMinutes.toString().padLeft(2, '0')}:${(l.timestamp.inSeconds % 60).toString().padLeft(2, '0')}.${((l.timestamp.inMilliseconds % 1000) ~/ 10).toString().padLeft(2, '0')}] ${l.text}',
            )
            .join('\n');

    final savedContent = await showAppBottomSheet<String>(
      context: context,
      title: l10n.tr('attachLrc'),
      subtitle: widget.song.title,
      builder: (_) => LyricsEditorSheetBody(initialText: initialText),
    );

    if (savedContent == null || savedContent.isEmpty || !mounted) return;

    var content = savedContent;
    if (!content.contains('\n') && content.toLowerCase().endsWith('.lrc')) {
      try {
        content = await LrcParser.readBoundedImportFile(content);
      } on LrcImportException {
        if (mounted) {
          AppSnackBar.show(
            context,
            AppLocalizations.of(context).tr('lyricsTooLargeOrInvalid'),
            isError: true,
          );
        }
        return;
      } catch (_) {
        if (mounted) {
          AppSnackBar.show(
            context,
            AppLocalizations.of(context).tr('lrcFileNotFound'),
            isError: true,
          );
        }
        return;
      }
    } else if (content.length > LrcParser.maxDecodedChars) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('lyricsTooLargeOrInvalid'),
          isError: true,
        );
      }
      return;
    }

    final parsed = LrcParser.parse(content);
    await _resolver.saveUserOverride(targetSongId, content);
    if (!mounted || widget.song.id != targetSongId) return;
    setState(() {
      _lines = parsed;
      _plainLyrics = parsed.isEmpty ? content : null;
      _sourceType = LyricsSourceType.userOverride;
      _sourceKey = 'lyricsSourceUserOverride';
      _isInstrumental = false;
      _errorMessage = null;
      _lastActiveIndex = -1;
    });
  }

  void _syncLineKeys(int count) {
    if (_lineKeys.length == count) return;
    _lineKeys = List<GlobalKey>.generate(count, (_) => GlobalKey());
  }

  void _nudgeOffset(int deltaMs) {
    HapticFeedback.selectionClick();
    final next = deltaMs == 0 ? 0 : (_offsetMs + deltaMs).clamp(-10000, 10000);
    setState(() {
      _offsetMs = next;
      _lastActiveIndex = -1;
    });
    if (sl.isRegistered<AppStorage>()) {
      unawaited(sl<AppStorage>().setValue(_offsetStorageKey, next));
    }
  }

  String _formatOffsetLabel() {
    if (_offsetMs == 0) return '0.0s';
    final seconds = _offsetMs / 1000.0;
    final sign = seconds > 0 ? '+' : '';
    return '$sign${seconds.toStringAsFixed(1)}s';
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
    if (_userScrolling ||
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

  Widget _buildCompactActionIcon({
    required VoidCallback onPressed,
    required Widget icon,
    required String tooltip,
  }) {
    return IconButton(
      onPressed: onPressed,
      icon: icon,
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _buildActionBar(
    BuildContext context, {
    String? badge,
    bool showOffsetControls = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 12, 2),
      child: Row(
        children: [
          if (badge != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colorScheme.onSurface.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ),
            )
          else if (showOffsetControls)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _nudgeOffset(-500),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Text(
                        '-0.5s',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _offsetMs != 0 ? () => _nudgeOffset(0) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 3,
                      ),
                      child: Text(
                        _formatOffsetLabel(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: _offsetMs != 0
                              ? colorScheme.primary
                              : colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => _nudgeOffset(500),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Text(
                        '+0.5s',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 6),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildCompactActionIcon(
                      onPressed: _cycleFontScale,
                      icon: const Icon(Icons.format_size_rounded, size: 18),
                      tooltip: l10n.tr('lyricsFontSize'),
                    ),
                    _buildCompactActionIcon(
                      onPressed: _toggleAlignment,
                      icon: Icon(
                        _centered
                            ? Icons.format_align_center_rounded
                            : Icons.format_align_left_rounded,
                        size: 18,
                      ),
                      tooltip: l10n.tr('lyricsAlignment'),
                    ),
                    if (_lines.isNotEmpty ||
                        (_plainLyrics?.isNotEmpty ?? false))
                      _buildCompactActionIcon(
                        onPressed: _shareLyricsExcerpt,
                        icon: const Icon(Icons.share_rounded, size: 18),
                        tooltip: l10n.tr('shareLyrics'),
                      ),
                    if (_sourceType == LyricsSourceType.userOverride)
                      _buildCompactActionIcon(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          _resetUserOverride();
                        },
                        icon: Icon(
                          Icons.restart_alt_rounded,
                          size: 19,
                          color: colorScheme.primary,
                        ),
                        tooltip: l10n.tr('resetLyricsOverride'),
                      ),
                    if (_resolver.getPolicy() != OnlineLyricsPolicy.off)
                      _buildCompactActionIcon(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          _searchCandidatesAndPick();
                        },
                        icon: Icon(
                          Icons.refresh_rounded,
                          size: 19,
                          color: colorScheme.onSurface.withValues(alpha: 0.72),
                        ),
                        tooltip: l10n.tr('searchOnlineLyrics'),
                      ),
                    _buildCompactActionIcon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        _openEditorSheet();
                      },
                      icon: Icon(
                        Icons.edit_note_rounded,
                        size: 20,
                        color: colorScheme.onSurface.withValues(alpha: 0.72),
                      ),
                      tooltip: l10n.tr('attachLrc'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            if (_isFetchingOnline) ...[
              const SizedBox(height: 12),
              Text(
                l10n.tr('fetchingLyrics'),
                style: TextStyle(
                  fontSize: 13,
                  color: colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (_isInstrumental) {
      return Column(
        children: [
          _buildActionBar(context),
          Expanded(
            child: EmptyStateView(
              icon: Icons.piano_rounded,
              title: l10n.tr('instrumentalTrack'),
              subtitle: l10n.tr('instrumentalTrackSub'),
            ),
          ),
        ],
      );
    }

    if (_lines.isEmpty && _plainLyrics == null) {
      final canOnline = _resolver.getPolicy() != OnlineLyricsPolicy.off;
      return EmptyStateView(
        icon: _errorMessage != null
            ? Icons.wifi_off_rounded
            : Icons.lyrics_outlined,
        title: _errorMessage != null
            ? l10n.tr('lyricsFetchFailed')
            : l10n.tr('noSyncedLyrics'),
        subtitle: _errorMessage ?? l10n.tr('lyricsNotFoundSub'),
        action: Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            if (canOnline)
              FilledButton.icon(
                onPressed: _searchCandidatesAndPick,
                icon: const Icon(Icons.search_rounded, size: 18),
                label: Text(
                  _errorMessage != null
                      ? l10n.tr('retry')
                      : l10n.tr('searchOnlineLyrics'),
                ),
              ),
            FilledButton.tonalIcon(
              onPressed: _openEditorSheet,
              icon: const Icon(Icons.edit_note_rounded, size: 18),
              label: Text(l10n.tr('attachLrc')),
            ),
          ],
        ),
      );
    }

    if (_lines.isEmpty && _plainLyrics != null) {
      final badgeText = _sourceKey != null
          ? '${l10n.tr(_sourceKey!)} · ${l10n.tr('unsyncedLyrics')}'
          : l10n.tr('unsyncedLyrics');
      return Column(
        children: [
          _buildActionBar(context, badge: badgeText),
          Expanded(
            child: _buildEdgeFade(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
                child: Align(
                  alignment: _centered
                      ? Alignment.topCenter
                      : Alignment.topLeft,
                  child: SelectableText(
                    _plainLyrics!,
                    textAlign: _centered ? TextAlign.center : TextAlign.start,
                    style: TextStyle(
                      fontSize: 18 * _fontScale,
                      fontWeight: FontWeight.w600,
                      height: 1.65,
                      letterSpacing: -0.2,
                      color: colorScheme.onSurface.withValues(alpha: 0.86),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _buildActionBar(
          context,
          badge: _sourceKey != null ? l10n.tr(_sourceKey!) : null,
          showOffsetControls: true,
        ),
        Expanded(
          child: BlocBuilder<PlayerBloc, PlayerState>(
            buildWhen: (previous, current) =>
                _activeIndexFor(previous.position) !=
                _activeIndexFor(current.position),
            builder: (context, playerState) {
              final activeIdx = _activeIndexFor(playerState.position);
              _syncLineKeys(_lines.length);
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
                          children: List<Widget>.generate(_lines.length, (
                            index,
                          ) {
                            final line = _lines[index];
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
                                    Duration(milliseconds: _offsetMs);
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
                                  alignment: _centered
                                      ? Alignment.center
                                      : Alignment.centerLeft,
                                  duration:
                                      MediaQuery.disableAnimationsOf(context)
                                      ? Duration.zero
                                      : const Duration(milliseconds: 240),
                                  curve: Curves.easeOutCubic,
                                  child: AnimatedDefaultTextStyle(
                                    duration:
                                        MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 240),
                                    curve: Curves.easeOutCubic,
                                    style: TextStyle(
                                      fontSize: 19.5 * _fontScale,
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
                                        textAlign: _centered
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
          ),
        ),
      ],
    );
  }
}
