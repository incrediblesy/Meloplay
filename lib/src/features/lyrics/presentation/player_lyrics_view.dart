import 'dart:async';

import 'package:meloplay/src/features/lyrics/presentation/widgets/synced_lyrics_panel.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/lyrics/data/current_track_lyrics_cache.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver_factory.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/features/lyrics/presentation/lyrics_editor_sheet.dart';
import 'package:meloplay/src/features/lyrics/presentation/widgets/player_lyrics_action_bar.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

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
  CurrentTrackLyricsCache? get _cache =>
      context.read<CurrentTrackLyricsCache?>();

  List<LrcLine> _lines = const [];
  String? _plainLyrics;
  String? _sourceKey;
  LyricsSourceType _sourceType = LyricsSourceType.none;
  bool _isInstrumental = false;
  bool _isLoading = true;
  bool _isFetchingOnline = false;
  String? _errorMessage;
  int _loadEpoch = 0;
  int _offsetMs = 0;
  double _fontScale = 1.0;
  bool _centered = false;

  @override
  void initState() {
    super.initState();
    final preferences = AppScope.maybe<AppPreferences>(context);
    final resolverFactory = AppScope.maybe<LyricsResolverFactory>(context);
    _resolver =
        resolverFactory?.create(_onlineService) ??
        LyricsResolver(onlineService: _onlineService);
    if (preferences != null) {
      _fontScale = preferences
          .getOrDefault<double>(PreferenceKey.lyricsFontScale, 1.0)
          .clamp(0.85, 1.35);
      _centered = preferences.getOrDefault<bool>(
        PreferenceKey.lyricsCentered,
        false,
      );
    }
    _loadLyrics();
  }

  void _persistLyricsPreference(PreferenceKey key, Object? value) {
    final preferences = AppScope.maybe<AppPreferences>(context);
    if (preferences == null) return;
    unawaited(
      preferences.set(key, value).catchError((Object error, StackTrace stack) {
        unawaited(
          ErrorLogger.instance.recordError(
            error,
            stack,
            context: 'LyricsPreference',
          ),
        );
      }),
    );
  }

  void _persistLyricsOffset(int offsetMs) {
    final preferences = AppScope.maybe<AppPreferences>(context);
    if (preferences == null) return;
    unawaited(
      preferences.setLyricsOffsetMs(widget.song.id, offsetMs).catchError((
        Object error,
        StackTrace stack,
      ) {
        unawaited(
          ErrorLogger.instance.recordError(
            error,
            stack,
            context: 'LyricsOffset',
          ),
        );
      }),
    );
  }

  void _cycleFontScale() {
    final next = _fontScale < 0.95 ? 1.0 : (_fontScale < 1.15 ? 1.22 : 0.88);
    setState(() => _fontScale = next);
    _persistLyricsPreference(PreferenceKey.lyricsFontScale, next);
  }

  void _toggleAlignment() {
    final next = !_centered;
    setState(() => _centered = next);
    _persistLyricsPreference(PreferenceKey.lyricsCentered, next);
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
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: 'ShareLyrics'),
      );
    }
  }

  @override
  void didUpdateWidget(covariant PlayerLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.song.id != widget.song.id) {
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
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadLyrics({bool forceOnline = false}) async {
    final epoch = ++_loadEpoch;
    final song = widget.song;

    final savedOffset =
        AppScope.maybe<AppPreferences>(context)?.lyricsOffsetMs(song.id) ?? 0;

    final cache = _cache;
    if (forceOnline) cache?.clear();
    final cached = forceOnline ? null : cache?.peek(song, _resolver);
    if (cached != null) {
      _offsetMs = savedOffset.clamp(-10000, 10000);
      _applyResolution(cached);
      return;
    }

    setState(() {
      _isLoading = true;
      _isFetchingOnline =
          forceOnline && _resolver.getPolicy() != OnlineLyricsPolicy.off;
      _errorMessage = null;
      _offsetMs = savedOffset.clamp(-10000, 10000);
    });

    try {
      final resolution = !forceOnline && cache != null
          ? await cache.resolve(song, _resolver)
          : await _resolver.resolve(song, forceOnline: forceOnline);
      if (!mounted || epoch != _loadEpoch) return;
      if (forceOnline) cache?.store(song, _resolver, resolution);
      _applyResolution(resolution);
    } catch (error, stack) {
      if (!mounted || epoch != _loadEpoch) return;
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'LyricsResolve',
        ),
      );
      setState(() {
        _errorMessage = 'lyricsFetchFailed';
        _isLoading = false;
        _isFetchingOnline = false;
      });
    }
  }

  void _applyResolution(LyricsResolution resolution) {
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
    final id = widget.song.id;
    ++_loadEpoch;
    _cache?.clear();
    try {
      await _resolver.clearUserOverride(id);
    } catch (error, stack) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('error'),
          isError: true,
        );
      }
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'ResetLyricsOverride',
        ),
      );
      return;
    }
    if (!mounted || widget.song.id != id) return;
    await _loadLyrics();
  }

  Future<void> _searchCandidatesAndPick() async {
    if (_resolver.getPolicy() == OnlineLyricsPolicy.off) return;
    _cache?.clear();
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
        _cache?.store(song, _resolver, applied);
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
        scrollContent: false,
        subtitle: song.title,
        builder: (sheetCtx) => ListView.separated(
          shrinkWrap: true,
          itemCount: candidates.length.clamp(0, 8),
          separatorBuilder: (_, _) =>
              const Divider(height: AppSizing.strokeThin),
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
      _cache?.store(song, _resolver, applied);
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
    } catch (error, stack) {
      if (!mounted || epoch != _loadEpoch) return;
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: 'LyricsSearch'),
      );
      setState(() {
        _errorMessage = 'lyricsFetchFailed';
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
    if (!mounted || widget.song.id != targetSongId) return;
    ++_loadEpoch;
    _cache?.clear();
    try {
      await _resolver.saveUserOverride(targetSongId, content);
    } catch (error, stack) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('error'),
          isError: true,
        );
      }
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'SaveLyricsOverride',
        ),
      );
      return;
    }
    if (!mounted || widget.song.id != targetSongId) return;
    final resolution = LyricsResolution(
      sourceType: LyricsSourceType.userOverride,
      lines: parsed,
      plainText: parsed.isEmpty ? content : null,
    );
    _cache?.store(widget.song, _resolver, resolution);
    _applyResolution(resolution);
  }

  void _nudgeOffset(int deltaMs) {
    HapticFeedback.selectionClick();
    final next = deltaMs == 0 ? 0 : (_offsetMs + deltaMs).clamp(-10000, 10000);
    setState(() {
      _offsetMs = next;
    });
    _persistLyricsOffset(next);
  }

  String _formatOffsetLabel() {
    if (_offsetMs == 0) return '0.0s';
    final seconds = _offsetMs / 1000.0;
    final sign = seconds > 0 ? '+' : '';
    return '$sign${seconds.toStringAsFixed(1)}s';
  }

  Widget _buildEdgeFade({required Widget child}) {
    return ShaderMask(
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          AppArtworkColors.foreground,
          AppArtworkColors.foreground,
          Colors.transparent,
        ],
        stops: [0.0, 0.1, 0.88, 1.0],
      ).createShader(bounds),
      blendMode: BlendMode.dstIn,
      child: child,
    );
  }

  Widget _buildActionBar({String? badge, bool showOffsetControls = false}) =>
      PlayerLyricsActionBar(
        sourceType: _sourceType,
        policy: _resolver.getPolicy(),
        hasLyrics: _lines.isNotEmpty || (_plainLyrics?.isNotEmpty ?? false),
        centered: _centered,
        offsetMs: _offsetMs,
        offsetLabel: _formatOffsetLabel(),
        onNudgeOffset: _nudgeOffset,
        onCycleFontScale: _cycleFontScale,
        onToggleAlignment: _toggleAlignment,
        onShare: _shareLyricsExcerpt,
        onResetOverride: _resetUserOverride,
        onSearchOnline: _searchCandidatesAndPick,
        onEdit: _openEditorSheet,
        badge: badge,
        showOffsetControls: showOffsetControls,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return AppLoadingView(
        message: _isFetchingOnline ? l10n.tr('fetchingLyrics') : null,
      );
    }

    if (_isInstrumental) {
      return Column(
        children: [
          _buildActionBar(),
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
        subtitle: l10n.tr('lyricsNotFoundSub'),
        action: Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          alignment: WrapAlignment.center,
          children: [
            if (canOnline)
              FilledButton.icon(
                onPressed: _searchCandidatesAndPick,
                icon: const Icon(Icons.search_rounded, size: AppSizing.size18),
                label: Text(
                  _errorMessage != null
                      ? l10n.tr('retry')
                      : l10n.tr('searchOnlineLyrics'),
                ),
              ),
            FilledButton.tonalIcon(
              onPressed: _openEditorSheet,
              icon: const Icon(Icons.edit_note_rounded, size: AppSizing.size18),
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
          _buildActionBar(badge: badgeText),
          Expanded(
            child: _buildEdgeFade(
              child: SingleChildScrollView(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                child: Align(
                  alignment: _centered
                      ? Alignment.topCenter
                      : Alignment.topLeft,
                  child: SelectableText(
                    _plainLyrics!,
                    textAlign: _centered ? TextAlign.center : TextAlign.start,
                    style: TextStyle(
                      fontSize: AppSizing.font18 * _fontScale,
                      fontWeight: FontWeight.w600,
                      height: AppSizing.lineHeightRelaxed,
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
          badge: _sourceKey != null ? l10n.tr(_sourceKey!) : null,
          showOffsetControls: true,
        ),
        Expanded(
          child: SyncedLyricsPanel(
            key: ValueKey(widget.song.id),
            lines: _lines,
            offsetMs: _offsetMs,
            fontScale: _fontScale,
            centered: _centered,
          ),
        ),
      ],
    );
  }
}
