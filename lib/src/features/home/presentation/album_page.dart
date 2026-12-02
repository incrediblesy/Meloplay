import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/media_collection_header.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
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
  List<SongModel> _songs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSongs();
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
  }

  int _displayTrackNumber(SongModel song, int index) {
    final raw = song.track ?? 0;
    final parsed = raw > 0 ? raw % 1000 : 0;
    return parsed > 0 ? parsed : index + 1;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = _isLoading ? widget.album.numOfSongs : _songs.length;

    return ThemedScaffold(
      title: '',
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: RefreshIndicator(
        onRefresh: _loadSongs,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: MediaCollectionHeader(
                id: widget.album.id,
                artworkKind: ArtworkKind.album,
                heroTag: 'album_art_${widget.album.id}',
                title: widget.album.album,
                subtitle:
                    '${widget.album.artist ?? 'Unknown Artist'} • $count ${l10n.tr(count == 1 ? 'songSingular' : 'songPlural')}',
                songs: _songs,
                artworkSize: 210,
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
    );
  }
}
