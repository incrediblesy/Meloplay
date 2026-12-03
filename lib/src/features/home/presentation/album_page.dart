import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/media_collection_header.dart';
import 'package:meloplay/src/core/shared/smart_collection_scaffold.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';

class AlbumPage extends StatefulWidget {
  const AlbumPage({super.key, required this.album, this.repository});

  final AlbumModel album;
  final HomeRepository? repository;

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
    final repo = widget.repository ?? sl<HomeRepository>();
    final songs = await repo.getSongsByAlbum(widget.album.id);
    final sorted = List<SongModel>.from(songs)
      ..sort((a, b) {
        final ta = a.track ?? 0;
        final tb = b.track ?? 0;
        if (ta > 0 && tb > 0 && ta != tb) return ta.compareTo(tb);
        if (ta > 0 && tb <= 0) return -1;
        if (tb > 0 && ta <= 0) return 1;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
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
  }

  int _displayTrackNumber(SongModel song, int index) {
    final raw = song.track ?? 0;
    final parsed = raw > 0 ? raw % 1000 : 0;
    return parsed > 0 ? parsed : index + 1;
  }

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
    final runtime = _isLoading ? '' : formatTotalRuntime(_songs);
    final subtitleParts = <String>[
      widget.album.artist ?? 'Unknown Artist',
      if (year != null) '$year',
      '$count ${l10n.tr(count == 1 ? 'songSingular' : 'songPlural')}',
      if (runtime.isNotEmpty) runtime,
    ];

    return SmartCollectionScaffold(
      title: widget.album.album,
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
        heroTag: 'album_art_${widget.album.id}',
        title: widget.album.album,
        subtitle: subtitleParts.join(' • '),
        songs: _songs,
        artworkSize: 210,
        ambientColor: _ambientColor,
      ),
      itemBuilder: (context, song, index) => SongListTile(
        song: song,
        songs: _songs,
        showAlbumArt: false,
        trackNumber: _displayTrackNumber(song, index),
      ),
    );
  }
}
