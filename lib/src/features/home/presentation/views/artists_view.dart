import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/cached_artwork.dart';
import 'package:meloplay/src/core/shared/collection_actions.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/quick_play_button.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class ArtistsView extends StatefulWidget {
  const ArtistsView({super.key});

  @override
  State<ArtistsView> createState() => _ArtistsViewState();
}

class _ArtistsViewState extends State<ArtistsView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<HomeBloc>();
    if (bloc.state.artists.isEmpty) {
      bloc.add(GetArtistsEvent());
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<HomeBloc, HomeState>(
      buildWhen: (prev, curr) =>
          prev.artists != curr.artists || prev.isLoading != curr.isLoading,
      builder: (context, state) {
        if (state.isLoading && state.artists.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.artists.isEmpty) {
          final l10n = AppLocalizations.of(context);
          return EmptyStateView(
            icon: Icons.person_outline_rounded,
            title: l10n.tr('noArtists'),
            subtitle: l10n.tr('pullToRefresh'),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            context.read<HomeBloc>().add(
              GetArtistsEvent(forceRefresh: true),
            );
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth >= 900
                  ? 4
                  : constraints.maxWidth >= 600
                  ? 3
                  : 2;

              return GridView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(500),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                addAutomaticKeepAlives: false,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 20,
                  childAspectRatio: 0.80,
                ),
                itemCount: state.artists.length,
                itemBuilder: (context, index) {
                  final artist = state.artists[index];
                  return RepaintBoundary(child: _ArtistCard(artist: artist));
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _ArtistCard extends StatelessWidget {
  const _ArtistCard({required this.artist});

  final ArtistModel artist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final trackCount = artist.numberOfTracks ?? 0;
    final countLabel =
        '$trackCount ${l10n.tr(trackCount == 1 ? 'songSingular' : 'songPlural')}';

    Future<List<SongModel>> fetchSongs() =>
        context.read<HomeBloc>().repository.getSongsByArtist(artist.id);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.of(
        context,
      ).pushNamed(AppRouter.artistRoute, arguments: artist),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: artist.artist,
        subtitle: countLabel,
        fetchSongs: fetchSongs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Column(
          children: [
            Expanded(
              child: AspectRatio(
                aspectRatio: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.36 : 0.10,
                        ),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'artist_art_${artist.id}',
                        child: ClipOval(
                          child: CachedArtwork(
                            id: artist.id,
                            type: ArtworkType.ARTIST,
                            size: null,
                            decodeSize: 512,
                            borderRadius: 0,
                            placeholderIcon: Icons.person_rounded,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: QuickPlayButton(
                          iconSize: 18,
                          onTap: () => playCollection(context, fetchSongs),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              artist.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
                letterSpacing: -0.15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              countLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurface.withValues(alpha: 0.58),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
