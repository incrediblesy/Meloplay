import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/media_collection_header.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class AlbumPage extends StatefulWidget {
  const AlbumPage({super.key, required this.album, this.repository});

  final AlbumModel album;
  final HomeRepository? repository;

  @override
  State<AlbumPage> createState() => _AlbumPageState();
}

class _AlbumPageState extends State<AlbumPage> {
  final ScrollController _scrollController = ScrollController();
  List<SongModel> _songs = [];
  bool _isLoading = true;
  bool _isCollapsed = false;
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _ambientColor = ArtworkColorExtractor.peekArtwork(
      widget.album.id,
      ArtworkKind.album,
    );
    _resolveAmbientColor();
    _loadSongs();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    final collapsed =
        _scrollController.hasClients && _scrollController.offset > 210;
    if (collapsed != _isCollapsed) {
      setState(() => _isCollapsed = collapsed);
    }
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
    final colorScheme = Theme.of(context).colorScheme;
    final count = _isLoading ? widget.album.numOfSongs : _songs.length;
    final year = _albumYear;
    final runtime = _isLoading ? '' : formatTotalRuntime(_songs);
    final subtitleParts = <String>[
      widget.album.artist ?? 'Unknown Artist',
      if (year != null) '$year',
      '$count ${l10n.tr(count == 1 ? 'songSingular' : 'songPlural')}',
      if (runtime.isNotEmpty) runtime,
    ];

    final collapsedBg = _ambientColor != null
        ? Color.alphaBlend(
            _ambientColor!.withValues(
              alpha: Theme.of(context).brightness == Brightness.dark
                  ? 0.24
                  : 0.14,
            ),
            colorScheme.surface,
          )
        : colorScheme.surface;

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: buildCollectionAmbientGradient(context, _ambientColor),
        ),
        child: RefreshIndicator(
          onRefresh: _loadSongs,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverAppBar(
                pinned: true,
                elevation: 0,
                scrolledUnderElevation: 0,
                backgroundColor: _isCollapsed
                    ? collapsedBg.withValues(alpha: 0.94)
                    : Colors.transparent,
                surfaceTintColor: Colors.transparent,
                title: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: _isCollapsed ? 1.0 : 0.0,
                  child: Text(
                    widget.album.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: MediaCollectionHeader(
                  id: widget.album.id,
                  artworkKind: ArtworkKind.album,
                  heroTag: 'album_art_${widget.album.id}',
                  title: widget.album.album,
                  subtitle: subtitleParts.join(' • '),
                  songs: _songs,
                  artworkSize: 210,
                  ambientColor: _ambientColor,
                ),
              ),
              if (_isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_songs.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyStateView(
                    icon: Icons.album_rounded,
                    title: l10n.tr('noSongs'),
                  ),
                )
              else
                SliverFixedExtentList(
                  itemExtent: AppSizing.songListExtent,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final song = _songs[index];
                      return RepaintBoundary(
                        child: SongListTile(
                          song: song,
                          songs: _songs,
                          showAlbumArt: false,
                          trackNumber: _displayTrackNumber(song, index),
                        ),
                      );
                    },
                    childCount: _songs.length,
                    addAutomaticKeepAlives: false,
                  ),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSizing.bottomBarClearance),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
