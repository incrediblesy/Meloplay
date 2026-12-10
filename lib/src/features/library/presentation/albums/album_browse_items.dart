import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/shared/presentation/songs/collection_actions.dart';
import 'package:meloplay/src/shared/media/presentation/songs/quick_play_button.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class AlbumBrowseCard extends StatelessWidget {
  const AlbumBrowseCard({required this.album, super.key});

  final AlbumModel album;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final subtitle =
        '${album.artist ?? l10n.tr('unknown')} • ${album.numOfSongs} ${l10n.tr(album.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByAlbum(album.id);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.albumRoute, arguments: album),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: album.album,
        subtitle: subtitle,
        fetchSongs: fetchSongs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colorScheme.onSurface.withValues(
                    alpha: isDark ? 0.12 : 0.08,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.10),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag:
                          'album_art_${album.getMap['group_key'] ?? '${album.id}_${album.album}_${album.artist ?? ''}'}',
                      child: CachedArtwork(
                        id: album.id,
                        type: ArtworkKind.album,
                        size: null,
                        decodeSize: 512,
                        borderRadius: 0,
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
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              album.album,
              maxLines: 2,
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
              subtitle,
              maxLines: 2,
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

class AlbumBrowseListTile extends StatelessWidget {
  const AlbumBrowseListTile({required this.album, super.key});

  final AlbumModel album;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final subtitle =
        '${album.artist ?? l10n.tr('unknown')} • ${album.numOfSongs} ${l10n.tr(album.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByAlbum(album.id);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.albumRoute, arguments: album),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: album.album,
        subtitle: subtitle,
        fetchSongs: fetchSongs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colorScheme.onSurface.withValues(
                    alpha: isDark ? 0.12 : 0.08,
                  ),
                ),
              ),
              child: Hero(
                tag:
                    'album_art_${album.getMap['group_key'] ?? '${album.id}_${album.album}_${album.artist ?? ''}'}',
                child: CachedArtwork(
                  id: album.id,
                  type: ArtworkKind.album,
                  size: 54,
                  decodeSize: 160,
                  borderRadius: 11,
                  placeholderIcon: Icons.album_rounded,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.15,
                    ),
                  ),
                  const SizedBox(height: 2.5),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: colorScheme.onSurface.withValues(alpha: 0.58),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            QuickPlayButton(
              iconSize: 18,
              padding: const EdgeInsets.all(6),
              onTap: () => playCollection(context, fetchSongs),
            ),
          ],
        ),
      ),
    );
  }
}
