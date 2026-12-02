import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/home/presentation/views/folders_view.dart';

class FolderPage extends StatelessWidget {
  const FolderPage({super.key, required this.folder});

  final FolderGroup folder;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final songs = folder.songs;

    return ThemedScaffold(
      title: folder.name,
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: songs.isEmpty
          ? EmptyStateView(
              icon: Icons.folder_open_rounded,
              title: AppLocalizations.of(context).tr('noSongs'),
            )
          : CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          folder.path,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.58,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${songs.length} ${songs.length == 1 ? 'song' : 'songs'}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.75,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        PlayShuffleBar(songs: songs),
                      ],
                    ),
                  ),
                ),
                SliverFixedExtentList(
                  itemExtent: AppSizing.songListExtent,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => RepaintBoundary(
                      child: SongListTile(song: songs[index], songs: songs),
                    ),
                    childCount: songs.length,
                    addAutomaticKeepAlives: false,
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: AppSizing.bottomBarClearance)),
              ],
            ),
    );
  }
}
