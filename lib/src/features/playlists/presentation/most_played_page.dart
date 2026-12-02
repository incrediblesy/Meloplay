import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/listening_insights_card.dart';

class MostPlayedPage extends StatefulWidget {
  const MostPlayedPage({super.key, this.repository});

  final SongRepository? repository;

  @override
  State<MostPlayedPage> createState() => _MostPlayedPageState();
}

class _MostPlayedPageState extends State<MostPlayedPage> {
  List<SongModel> _songs = [];
  Map<String, int> _playCounts = const {};
  int _totalPlays = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadMostPlayed());
  }

  Future<void> _loadMostPlayed() async {
    final repo = widget.repository ?? sl<SongRepository>();
    final songs = await repo.getMostPlayedSongs();
    final counts = <String, int>{
      for (final song in songs)
        song.id.toString(): repo.getPlayCount(song.id.toString()),
    };
    final total = repo.getTotalPlaysForSongs(songs);
    if (!mounted) return;
    setState(() {
      _songs = songs;
      _playCounts = counts;
      _totalPlays = total;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return ThemedScaffold(
      title: l10n.tr('mostPlayed'),
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _songs.isEmpty
          ? EmptyStateView(
              icon: Icons.trending_up_rounded,
              title: l10n.tr('noListeningHistory'),
              subtitle: l10n.tr('noListeningHistorySub'),
            )
          : RefreshIndicator(
              onRefresh: _loadMostPlayed,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        AppSpacing.smMd,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_songs.length} ${l10n.tr(_songs.length == 1 ? 'songSingular' : 'songPlural')} • ${l10n.tr('totalPlays')}: $_totalPlays',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.smMd),
                          ListeningInsightsCard(
                            songs: _songs,
                            playCounts: _playCounts,
                            totalPlays: _totalPlays,
                          ),
                          const SizedBox(height: AppSpacing.smMd),
                          PlayShuffleBar(songs: _songs),
                        ],
                      ),
                    ),
                  ),
                  SliverFixedExtentList(
                    itemExtent: AppSizing.songListExtent,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => RepaintBoundary(
                        child: SongListTile(song: _songs[index], songs: _songs),
                      ),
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
