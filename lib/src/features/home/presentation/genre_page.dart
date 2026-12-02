import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class GenrePage extends StatefulWidget {
  const GenrePage({super.key, required this.genre, this.repository});

  final GenreModel genre;
  final HomeRepository? repository;

  @override
  State<GenrePage> createState() => _GenrePageState();
}

class _GenrePageState extends State<GenrePage> {
  List<SongModel> _songs = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs() async {
    final repo = widget.repository ?? sl<HomeRepository>();
    final songs = await repo.getSongsByGenre(widget.genre.id);
    if (!mounted) return;
    setState(() {
      _songs = songs;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ThemedScaffold(
      title: widget.genre.genre,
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
                  if (_songs.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_songs.length} ${_songs.length == 1 ? 'song' : 'songs'}',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.65,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            PlayShuffleBar(songs: _songs),
                          ],
                        ),
                      ),
                    ),
                  if (_songs.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: EmptyStateView(
                        icon: Icons.category_outlined,
                        title: AppLocalizations.of(context).tr('noSongs'),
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
