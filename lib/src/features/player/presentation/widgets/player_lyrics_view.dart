import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/helpers/lrc_parser.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/online_lyrics_service.dart';
import 'package:meloplay/src/core/shared/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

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
  static const String _instrumentalMarker = '__INSTRUMENTAL__';

  final ScrollController _scrollController = ScrollController();
  final OnlineLyricsService _onlineService = OnlineLyricsService();

  List<LrcLine> _lines = const [];
  List<GlobalKey> _lineKeys = const [];
  String? _plainLyrics;
  bool _isInstrumental = false;
  bool _isLoading = true;
  bool _isFetchingOnline = false;
  String? _errorMessage;
  int _lastActiveIndex = -1;
  int _loadEpoch = 0;

  String get _storageKey => 'custom_lyrics_${widget.song.id}';

  @override
  void initState() {
    super.initState();
    _loadLyrics();
  }

  @override
  void didUpdateWidget(covariant PlayerLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
      _loadLyrics();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadLyrics({bool forceOnline = false}) async {
    final epoch = ++_loadEpoch;
    final song = widget.song;

    setState(() {
      _isLoading = true;
      _isFetchingOnline = forceOnline;
      _errorMessage = null;
      _lastActiveIndex = -1;
    });

    if (!forceOnline) {
      final sidecar = await LrcParser.loadSidecar(song.data);
      if (!mounted || epoch != _loadEpoch) return;
      if (sidecar.isNotEmpty) {
        setState(() {
          _lines = sidecar;
          _plainLyrics = null;
          _isInstrumental = false;
          _isLoading = false;
        });
        return;
      }

      if (sl.isRegistered<AppStorage>()) {
        final saved = sl<AppStorage>().getNullable<String>(_storageKey);
        if (saved != null && saved.trim().isNotEmpty) {
          if (saved.trim() == _instrumentalMarker) {
            setState(() {
              _lines = const [];
              _plainLyrics = null;
              _isInstrumental = true;
              _isLoading = false;
            });
            return;
          }
          final parsed = LrcParser.parse(saved);
          setState(() {
            _lines = parsed;
            _plainLyrics = parsed.isEmpty ? saved.trim() : null;
            _isInstrumental = false;
            _isLoading = false;
          });
          return;
        }
      }
    }

    setState(() => _isFetchingOnline = true);

    try {
      final result = await _onlineService.fetchLyrics(
        title: song.title,
        artist: song.artist,
        album: song.album,
        durationMs: song.duration,
      );
      if (!mounted || epoch != _loadEpoch) return;

      if (result == null || result.isEmpty) {
        setState(() {
          _lines = const [];
          _plainLyrics = null;
          _isInstrumental = false;
          _isLoading = false;
          _isFetchingOnline = false;
        });
        return;
      }

      if (result.hasSynced) {
        final parsed = LrcParser.parse(result.syncedLyrics!);
        if (parsed.isNotEmpty) {
          if (sl.isRegistered<AppStorage>()) {
            await sl<AppStorage>().setValue(_storageKey, result.syncedLyrics!);
          }
          if (!mounted || epoch != _loadEpoch) return;
          setState(() {
            _lines = parsed;
            _plainLyrics = null;
            _isInstrumental = false;
            _isLoading = false;
            _isFetchingOnline = false;
          });
          return;
        }
      }

      if (result.hasPlain) {
        final plain = result.plainLyrics!.trim();
        if (sl.isRegistered<AppStorage>()) {
          await sl<AppStorage>().setValue(_storageKey, plain);
        }
        if (!mounted || epoch != _loadEpoch) return;
        setState(() {
          _lines = const [];
          _plainLyrics = plain;
          _isInstrumental = false;
          _isLoading = false;
          _isFetchingOnline = false;
        });
        return;
      }

      if (result.instrumental) {
        if (sl.isRegistered<AppStorage>()) {
          await sl<AppStorage>().setValue(_storageKey, _instrumentalMarker);
        }
        if (!mounted || epoch != _loadEpoch) return;
        setState(() {
          _lines = const [];
          _plainLyrics = null;
          _isInstrumental = true;
          _isLoading = false;
          _isFetchingOnline = false;
        });
        return;
      }

      setState(() {
        _isLoading = false;
        _isFetchingOnline = false;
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
    final initialText = _plainLyrics ??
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
      builder: (_) => _LyricsEditorSheetBody(initialText: initialText),
    );

    if (savedContent == null || savedContent.isEmpty || !mounted) return;

    var content = savedContent;
    if (!content.contains('\n') && content.toLowerCase().endsWith('.lrc')) {
      final file = File(content);
      if (!await file.exists()) {
        if (mounted) {
          AppSnackBar.show(
            context,
            AppLocalizations.of(context).tr('lrcFileNotFound'),
            isError: true,
          );
        }
        return;
      }
      content = await file.readAsString();
    }

    final parsed = LrcParser.parse(content);
    if (sl.isRegistered<AppStorage>()) {
      await sl<AppStorage>().setValue(_storageKey, content);
    }
    if (!mounted) return;
    setState(() {
      _lines = parsed;
      _plainLyrics = parsed.isEmpty ? content : null;
      _isInstrumental = false;
      _errorMessage = null;
      _lastActiveIndex = -1;
    });
  }

  void _syncLineKeys(int count) {
    if (_lineKeys.length == count) return;
    _lineKeys = List<GlobalKey>.generate(count, (_) => GlobalKey());
  }

  void _scrollToActive(int index) {
    if (index < 0 ||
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

  Widget _buildActionBar(BuildContext context, {String? badge}) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 12, 2),
      child: Row(
        children: [
          if (badge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                badge,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ),
          const Spacer(),
          IconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              _loadLyrics(forceOnline: true);
            },
            icon: Icon(
              Icons.refresh_rounded,
              size: 19,
              color: colorScheme.onSurface.withValues(alpha: 0.72),
            ),
            tooltip: l10n.tr('searchOnline'),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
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
            visualDensity: VisualDensity.compact,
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
            FilledButton.icon(
              onPressed: () => _loadLyrics(forceOnline: true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(l10n.tr('retry')),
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
      return Column(
        children: [
          _buildActionBar(context, badge: l10n.tr('unsyncedLyrics')),
          Expanded(
            child: _buildEdgeFade(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: SelectableText(
                    _plainLyrics!,
                    style: TextStyle(
                      fontSize: 18,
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
        _buildActionBar(context),
        Expanded(
          child: _buildEdgeFade(
            child: BlocSelector<PlayerBloc, PlayerState, Duration>(
              selector: (state) => state.position,
              builder: (context, position) {
                final activeIdx = LrcParser.activeLineIndex(_lines, position);
                _syncLineKeys(_lines.length);
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _scrollToActive(activeIdx),
                );

                return SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 48, 20, 96),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: List<Widget>.generate(_lines.length, (index) {
                      final line = _lines[index];
                      final isActive = index == activeIdx;
                      return InkWell(
                        key: _lineKeys[index],
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          context.read<PlayerBloc>().add(
                            PlayerSeek(line.timestamp),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 11,
                          ),
                          child: AnimatedScale(
                            scale: isActive ? 1.03 : 0.96,
                            alignment: Alignment.centerLeft,
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            child: AnimatedDefaultTextStyle(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              style: TextStyle(
                                fontSize: 19.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.2,
                                height: 1.32,
                                color: isActive
                                    ? colorScheme.onSurface
                                    : colorScheme.onSurface.withValues(
                                        alpha: 0.35,
                                      ),
                              ),
                              child: Text(line.text),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _LyricsEditorSheetBody extends StatefulWidget {
  const _LyricsEditorSheetBody({required this.initialText});

  final String initialText;

  @override
  State<_LyricsEditorSheetBody> createState() => _LyricsEditorSheetBodyState();
}

class _LyricsEditorSheetBodyState extends State<_LyricsEditorSheetBody> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          maxLines: 6,
          minLines: 3,
          decoration: InputDecoration(
            hintText: '[00:12.34] First line...\nor /path/to/song.lrc',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.tr('cancel')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () =>
                    Navigator.of(context).pop(_controller.text.trim()),
                child: Text(l10n.tr('saveLyrics')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
