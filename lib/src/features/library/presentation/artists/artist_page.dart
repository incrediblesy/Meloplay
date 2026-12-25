import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/collections/media_collection_header.dart';
import 'package:meloplay/src/app/widgets/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/features/library/data/library_catalog.dart';

class ArtistPage extends StatefulWidget {
  const ArtistPage({super.key, required this.artist, this.repository});

  final ArtistModel artist;
  final LibraryCatalog? repository;

  @override
  State<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends State<ArtistPage> {
  List<SongModel> _songs = [];
  bool _isLoading = true;
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    _ambientColor = ArtworkColorExtractor.peekArtwork(
      widget.artist.id,
      ArtworkKind.artist,
    );
    _resolveAmbientColor();
    _loadSongs();
  }

  void _resolveAmbientColor() {
    if (_ambientColor != null) return;
    unawaited(
      ArtworkColorExtractor.extractForArtwork(
        widget.artist.id,
        ArtworkKind.artist,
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
      final songs = await repo.getSongsByArtist(
        widget.artist.id,
        artistName: widget.artist.artist,
      );
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _isLoading = false;
      });
      if (_ambientColor == null && songs.isNotEmpty) {
        unawaited(
          ArtworkColorExtractor.extractForSong(songs.first.id).then((color) {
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = _isLoading
        ? (widget.artist.numberOfTracks ?? 0)
        : _songs.length;
    final runtime = _isLoading ? '' : formatTotalRuntime(_songs, l10n);
    final albumCount = widget.artist.numberOfAlbums ?? 0;
    final subtitleParts = <String>[
      '$count ${l10n.tr(count == 1 ? 'songSingular' : 'songPlural')}',
      if (albumCount > 0)
        '$albumCount ${l10n.tr(albumCount == 1 ? 'albumSingular' : 'albums')}',
      if (runtime.isNotEmpty) runtime,
    ];

    return SmartCollectionScaffold(
      title: l10n.mediaLabel(widget.artist.artist),
      icon: Icons.person_outline_rounded,
      accentColor: _ambientColor,
      songs: _songs,
      isLoading: _isLoading,
      emptyTitle: l10n.tr('noSongs'),
      showHeaderWhenEmpty: true,
      collapseOffset: 180,
      onRefresh: _loadSongs,
      customHeader: MediaCollectionHeader(
        id: widget.artist.id,
        artworkKind: ArtworkKind.artist,
        heroTag: 'artist_art_${widget.artist.id}_${widget.artist.artist}',
        title: l10n.mediaLabel(widget.artist.artist),
        subtitle: subtitleParts.join(' • '),
        songs: _songs,
        artworkSize: 168,
        isCircular: true,
        placeholderIcon: Icons.person_rounded,
        ambientColor: _ambientColor,
      ),
    );
  }
}
