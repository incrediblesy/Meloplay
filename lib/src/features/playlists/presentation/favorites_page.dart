import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/playlists/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  @override
  void initState() {
    super.initState();
    context.read<FavoritesBloc>().add(FetchFavorites());
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return ThemedScaffold(
      title: l10n.tr('likedSongs'),
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: BlocListener<SongBloc, SongState>(
        listener: (context, state) {
          if (state is ToggleFavoriteSuccess) {
            context.read<FavoritesBloc>().add(FetchFavorites());
          }
        },
        child: BlocBuilder<FavoritesBloc, FavoritesState>(
          builder: (context, state) {
            if (state is FavoritesLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is FavoritesError) {
              return Center(child: Text(state.message));
            }
            if (state is! FavoritesLoaded) {
              return const SizedBox.shrink();
            }

            final songs = state.favoriteSongs;
            if (songs.isEmpty) {
              return EmptyStateView(
                icon: Icons.favorite_border_rounded,
                title: l10n.tr('noLikedSongs'),
              );
            }

            return RefreshIndicator(
              onRefresh: () async {
                context.read<FavoritesBloc>().add(FetchFavorites());
              },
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
                            '${songs.length} ${l10n.tr(songs.length == 1 ? 'songSingular' : 'songPlural')}',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.smMd),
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
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSizing.bottomBarClearance),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
