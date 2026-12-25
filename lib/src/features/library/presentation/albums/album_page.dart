import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/collections/media_collection_header.dart';
import 'package:meloplay/src/app/widgets/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/features/library/data/library_catalog.dart';

class AlbumPage extends StatefulWidget {
  const AlbumPage({super.key, required this.album, this.repository});

  final AlbumModel album;
  final LibraryCatalog? repository;

  @override
  State<AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends State<AlbumPage> {
  List<SongModel> _songs = [];
  bool _isLoading = true;
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    _ambientColor = ArtworkColorExtractor.peekArtwork(
      widget.album.id,
      ArtworkKind.album,
    );
    _resolveAmbientColor();
    _loadSongs();
  }

  void _resolveAmbientColor() {
    if (_ambientColor != null) return;
    unawaited(
      ArtworkColorExtractor.extractForArtwork(
        widget.album.id,
        ArtworkKind.album,
      ).then((color) {
        if (!mounted || color == null) return;
        setState(() => _ambientColor = color);
      }),
    );
  }

  Future<void> _loadSongs() async {
    try {
      final repo =
          widget.repository ?? AppScope.require<LibraryCatalog>(context);
      final groupKey = widget.album.getMap['group_key'] as String?;
      final songs = await repo.getSongsByAlbum(
        widget.album.id,
        groupKey: groupKey,
        albumName: widget.album.album,
      );
      final sorted = sortAlbumTracks(songs);
      if (!mounted) return;
      setState(() {
        _songs = sorted;
        _isLoading = false;
      });
      if (_ambientColor == null && sorted.isNotEmpty) {
        unawaited(
          ArtworkColorExtractor.extractForSong(sorted.first.id).then((color) {
            if (!mounted || color == null || _ambientColor != null) return;
            setState(() => _ambientColor = color);
          }),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  int _displayTrackNumber(SongModel song, int index) {
    final parsed = song.resolvedTrackNumber;
    return parsed > 0 ? parsed : index + 1;
  }

  int get _discCount => _songs.map((s) => s.resolvedDiscNumber).toSet().length;

  int? get _albumYear {
    for (final song in _songs) {
      final y = song.year;
      if (y != null && y > 0) return y;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = _isLoading ? widget.album.numOfSongs : _songs.length;
    final year = _albumYear;
    final discCount = _isLoading ? 1 : _discCount;
    final isMultiDisc = discCount > 1;
    final runtime = _isLoading ? '' : formatTotalRuntime(_songs, l10n);
    final subtitleParts = <String>[
      l10n.mediaLabel(widget.album.artist, fallback: l10n.tr('unknown')),
      if (year != null) '$year',
      if (isMultiDisc) '$discCount ${l10n.tr('discs')}',
      '$count ${l10n.tr(count == 1 ? 'songSingular' : 'songPlural')}',
      if (runtime.isNotEmpty) runtime,
    ];

    return SmartCollectionScaffold(
      title: l10n.mediaLabel(widget.album.album),
      icon: Icons.album_rounded,
      accentColor: _ambientColor,
      songs: _songs,
      isLoading: _isLoading,
      emptyTitle: l10n.tr('noSongs'),
      showHeaderWhenEmpty: true,
      collapseOffset: 210,
      onRefresh: _loadSongs,
      customHeader: MediaCollectionHeader(
        id: widget.album.id,
        artworkKind: ArtworkKind.album,
        heroTag:
            'album_art_${widget.album.getMap['group_key'] ?? '${widget.album.id}_${widget.album.album}_${widget.album.artist ?? ''}'}',
        title: l10n.mediaLabel(widget.album.album),
        subtitle: subtitleParts.join(' • '),
        songs: _songs,
        artworkSize: 196,
        ambientColor: _ambientColor,
      ),
      itemBuilder: (context, song, index) => SongListTile(
        song: song,
        songs: _songs,
        showAlbumArt: false,
        trackNumber: _displayTrackNumber(song, index),
        discNumber: isMultiDisc ? song.resolvedDiscNumber : null,
      ),
      rowLeadingBuilder: isMultiDisc
          ? (context, index) {
              final disc = _songs[index].resolvedDiscNumber;
              final startsDisc =
                  index == 0 || _songs[index - 1].resolvedDiscNumber != disc;
              if (!startsDisc) return const SizedBox.shrink();
              return _DiscDivider(disc: disc);
            }
          : null,
    );
  }
}

/// Compact disc separator shown between tracks of a multi-disc album.
class _DiscDivider extends StatelessWidget {
  const _DiscDivider({required this.disc});

  final int disc;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.smMd,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Text(
            '${l10n.tr('discLabel')} $disc',
            style: TextStyle(
              fontSize: AppSizing.font12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Divider(
              height: AppSizing.strokeThin,
              color: ThemeColors.dividerSubtle(context),
            ),
          ),
        ],
      ),
    );
  }
}
