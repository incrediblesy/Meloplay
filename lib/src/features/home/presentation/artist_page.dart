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

class ArtistPage extends StatefulWidget {
  const ArtistPage({super.key, required this.artist, this.repository});

  final ArtistModel artist;
  final HomeRepository? repository;

  @override
  State<ArtistPage> createState() => _ArtistPageState();
}

class _ArtistPageState extends State<ArtistPage> {
  List<SongModel> _songs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs() async {
    final repo = widget.repository ?? sl<HomeRepository>();
    final songs = await repo.getSongsByArtist(widget.artist.id);
    if (!mounted) return;
    setState(() {
      _songs = songs;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = _isLoading
        ? (widget.artist.numberOfTracks ?? 0)
        : _songs.length;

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
                id: widget.artist.id,
                artworkType: ArtworkType.ARTIST,
                heroTag: 'artist_art_${widget.artist.id}',
                title: widget.artist.artist,
                subtitle:
                    '$count ${l10n.tr(count == 1 ? 'songSingular' : 'songPlural')}',
                songs: _songs,
                artworkSize: 176,
                isCircular: true,
                placeholderIcon: Icons.person_rounded,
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
                  icon: Icons.person_outline_rounded,
                  title: l10n.tr('noSongs'),
                ),
              )
            else
              SliverFixedExtentList(
                itemExtent: AppSizing.songListExtent,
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
            const SliverToBoxAdapter(child: SizedBox(height: AppSizing.bottomBarClearance)),
          ],
        ),
      ),
    );
  }
}
