import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/media_collection_header.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';
import 'package:on_audio_query/on_audio_query.dart';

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
    if (!mounted) return;
    setState(() {
      _songs = songs;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ThemedScaffold(
      title: '',
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadSongs,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: MediaCollectionHeader(
                      id: widget.album.id,
                      artworkType: ArtworkType.ALBUM,
                      heroTag: 'album_art_${widget.album.id}',
                      title: widget.album.album,
                      subtitle:
                          '${widget.album.artist ?? 'Unknown Artist'} • ${_songs.length} ${_songs.length == 1 ? 'song' : 'songs'}',
                      songs: _songs,
                      artworkSize: 210,
                    ),
                  ),
                  if (_songs.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyStateView(
                        icon: Icons.album_rounded,
                        title: AppLocalizations.of(context).tr('noSongs'),
                      ),
                    )
                  else
                    SliverFixedExtentList(
                      itemExtent: 70,
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => RepaintBoundary(
                          child: SongListTile(
                            song: _songs[index],
                            songs: _songs,
                          ),
                        ),
                        childCount: _songs.length,
                        addAutomaticKeepAlives: false,
                      ),
                    ),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
            ),
    );
  }
}
