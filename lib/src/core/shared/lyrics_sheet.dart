import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/helpers/lrc_parser.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/shared/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

/// Opens a synced local `.lrc` lyrics sheet with auto-scrolling and tap-to-seek.
Future<void> showLyricsSheet(BuildContext context, SongModel song) {
  return showAppBottomSheet<void>(
    context: context,
    title: AppLocalizations.of(context).tr('lyrics'),
    subtitle: '${song.title} • ${song.artist ?? 'Unknown Artist'}',
    builder: (_) => _LyricsSheetBody(songId: song.id, audioPath: song.data),
  );
}

class _LyricsSheetBody extends StatefulWidget {
  const _LyricsSheetBody({required this.songId, required this.audioPath});

  final int songId;
  final String audioPath;

  @override
  State<_LyricsSheetBody> createState() => _LyricsSheetBodyState();
}

class _LyricsSheetBodyState extends State<_LyricsSheetBody> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _lrcController = TextEditingController();
  List<LrcLine> _lines = const [];
  bool _isLoading = true;
  bool _isEditing = false;
  int _lastActiveIndex = -1;

  static const double _estimatedLineHeight = 52;

  String get _storageKey => 'custom_lyrics_${widget.songId}';

  @override
  void initState() {
    super.initState();
    _loadLyrics();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _lrcController.dispose();
    super.dispose();
  }

  Future<void> _loadLyrics() async {
    var parsed = await LrcParser.loadSidecar(widget.audioPath);
    if (parsed.isEmpty && sl.isRegistered<AppStorage>()) {
      final saved = sl<AppStorage>().getNullable<String>(_storageKey);
      if (saved != null && saved.trim().isNotEmpty) {
        parsed = LrcParser.parse(saved);
      }
    }
    if (!mounted) return;
    setState(() {
      _lines = parsed;
      _isLoading = false;
    });
  }

  Future<void> _saveCustomLyrics() async {
    final raw = _lrcController.text.trim();
    if (raw.isEmpty) return;

    String content = raw;
    if (!raw.contains('\n') && raw.toLowerCase().endsWith('.lrc')) {
      final file = File(raw);
      if (!await file.exists()) {
        if (mounted) {
          AppSnackBar.show(context, 'LRC file not found', isError: true);
        }
        return;
      }
      content = await file.readAsString();
    }

    final parsed = LrcParser.parse(content);
    if (parsed.isEmpty) {
      if (mounted) {
        AppSnackBar.show(
          context,
          'No valid [mm:ss.xx] timestamps found',
          isError: true,
        );
      }
      return;
    }

    if (sl.isRegistered<AppStorage>()) {
      await sl<AppStorage>().setValue(_storageKey, content);
    }

    if (!mounted) return;
    setState(() {
      _lines = parsed;
      _isEditing = false;
      _lastActiveIndex = -1;
    });
  }

  void _scrollToActive(int index) {
    if (index < 0 || index == _lastActiveIndex || !_scrollController.hasClients) {
      return;
    }
    _lastActiveIndex = index;
    final target = (index * _estimatedLineHeight - 110).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const SizedBox(
        height: 220,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_isEditing) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _lrcController,
            maxLines: 6,
            minLines: 3,
            decoration: InputDecoration(
              hintText: '[00:12.34] First line...\nor /path/to/song.lrc',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _isEditing = false),
                  child: Text(AppLocalizations.of(context).tr('cancel')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: _saveCustomLyrics,
                  child: Text(AppLocalizations.of(context).tr('saveLyrics')),
                ),
              ),
            ],
          ),
        ],
      );
    }

    if (_lines.isEmpty) {
      final l10n = AppLocalizations.of(context);
      return SizedBox(
        height: 260,
        child: EmptyStateView(
          icon: Icons.lyrics_outlined,
          title: l10n.tr('noSyncedLyrics'),
          subtitle:
              'Place a matching .lrc file next to this track, or attach one manually.',
          action: FilledButton.tonalIcon(
            onPressed: () => setState(() => _isEditing = true),
            icon: const Icon(Icons.edit_note_rounded),
            label: Text(l10n.tr('attachLrc')),
          ),
        ),
      );
    }

    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.56,
      child: BlocSelector<PlayerBloc, PlayerState, Duration>(
        selector: (state) => state.position,
        builder: (context, position) {
          final activeIdx = LrcParser.activeLineIndex(_lines, position);
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => _scrollToActive(activeIdx),
          );

          return ListView.builder(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 20),
            itemCount: _lines.length,
            itemBuilder: (context, index) {
              final line = _lines[index];
              final isActive = index == activeIdx;
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  HapticFeedback.selectionClick();
                  context.read<PlayerBloc>().add(PlayerSeek(line.timestamp));
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontSize: isActive ? 18 : 15.5,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                      height: 1.35,
                      color: isActive
                          ? colorScheme.primary
                          : colorScheme.onSurface.withValues(alpha: 0.52),
                    ),
                    child: Text(line.text),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
