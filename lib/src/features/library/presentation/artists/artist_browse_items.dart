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

class ArtistBrowseCard extends StatelessWidget {
  const ArtistBrowseCard({required this.artist, super.key});

  final ArtistModel artist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final countLabel = _artistSubtitle(artist, l10n);

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByArtist(artist.id);

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.artistRoute, arguments: artist),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: artist.artist,
        subtitle: countLabel,
        fetchSongs: fetchSongs,
      ),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: colorScheme.onSurface.withValues(
                    alpha: isDark ? 0.14 : 0.08,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.36 : 0.10),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'artist_art_${artist.id}_${artist.artist}',
                    child: ClipOval(
                      child: CachedArtwork(
                        id: artist.id,
                        type: ArtworkKind.artist,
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
          const SizedBox(height: 8),
          Text(
            artist.artist,
            maxLines: 2,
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
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: colorScheme.onSurface.withValues(alpha: 0.58),
            ),
          ),
        ],
      ),
    );
  }
}

class ArtistBrowseListTile extends StatelessWidget {
  const ArtistBrowseListTile({required this.artist, super.key});

  final ArtistModel artist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = AppLocalizations.of(context);
    final subtitle = _artistSubtitle(artist, l10n);

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByArtist(artist.id);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.artistRoute, arguments: artist),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: artist.artist,
        subtitle: subtitle,
        fetchSongs: fetchSongs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: colorScheme.onSurface.withValues(
                    alpha: isDark ? 0.14 : 0.08,
                  ),
                ),
              ),
              child: Hero(
                tag: 'artist_art_${artist.id}_${artist.artist}',
                child: ClipOval(
                  child: CachedArtwork(
                    id: artist.id,
                    type: ArtworkKind.artist,
                    size: 52,
                    decodeSize: 160,
                    borderRadius: 0,
                    placeholderIcon: Icons.person_rounded,
                  ),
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
                    artist.artist,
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

String _artistSubtitle(ArtistModel artist, AppLocalizations l10n) {
  final tracks = artist.numberOfTracks ?? 0;
  final albums = artist.numberOfAlbums ?? 0;
  final trackText =
      '$tracks ${l10n.tr(tracks == 1 ? 'songSingular' : 'songPlural')}';
  if (albums > 0) {
    final albumLabel = albums == 1
        ? l10n.tr('albumSingular')
        : l10n.tr('albums').toLowerCase();
    return '$albums $albumLabel • $trackText';
  }
  return trackText;
}
