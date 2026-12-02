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

class AlbumsView extends StatefulWidget {
  const AlbumsView({super.key});

  @override
  State<AlbumsView> createState() => _AlbumsViewState();
}

class _AlbumsViewState extends State<AlbumsView>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final bloc = context.read<HomeBloc>();
    if (bloc.state.albums.isEmpty) {
      bloc.add(GetAlbumsEvent());
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<HomeBloc, HomeState>(
      buildWhen: (prev, curr) =>
          prev.albums != curr.albums || prev.isLoading != curr.isLoading,
      builder: (context, state) {
        if (state.isLoading && state.albums.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (state.albums.isEmpty) {
          final l10n = AppLocalizations.of(context);
          return EmptyStateView(
            icon: Icons.album_rounded,
            title: l10n.tr('noAlbums'),
            subtitle: l10n.tr('pullToRefresh'),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            context.read<HomeBloc>().add(GetAlbumsEvent(forceRefresh: true));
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
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 18,
                  childAspectRatio: 0.78,
                ),
                itemCount: state.albums.length,
                itemBuilder: (context, index) {
                  final album = state.albums[index];
                  return RepaintBoundary(child: _AlbumCard(album: album));
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album});

  final AlbumModel album;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Future<List<SongModel>> fetchSongs() =>
        context.read<HomeBloc>().repository.getSongsByAlbum(album.id);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(
        context,
      ).pushNamed(AppRouter.albumRoute, arguments: album),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: album.album,
        subtitle:
            '${album.artist ?? 'Unknown'} • ${album.numOfSongs} ${AppLocalizations.of(context).tr(album.numOfSongs == 1 ? 'songSingular' : 'songPlural')}',
        fetchSongs: fetchSongs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.10),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'album_art_${album.id}',
                    child: CachedArtwork(
                      id: album.id,
                      type: ArtworkKind.album,
                      size: null,
                      decodeSize: 512,
                      borderRadius: 14,
                      placeholderIcon: Icons.album_rounded,
                    ),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: QuickPlayButton(
                      onTap: () => playCollection(context, fetchSongs),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              album.album,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
                letterSpacing: -0.15,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              '${album.artist ?? 'Unknown'} • ${album.numOfSongs}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurface.withValues(alpha: 0.58),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
