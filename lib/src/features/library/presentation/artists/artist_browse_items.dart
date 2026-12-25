import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/app/widgets/songs/collection_actions.dart';
import 'package:meloplay/src/shared/media/presentation/songs/quick_play_button.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class ArtistBrowseCard extends StatelessWidget {
  const ArtistBrowseCard({required this.artist, super.key});

  final ArtistModel artist;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final l10n = AppLocalizations.of(context);
    final countLabel = _artistSubtitle(artist, l10n);

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByArtist(artist.id);

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.soft),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.artistRoute, arguments: artist),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: l10n.mediaLabel(artist.artist),
        subtitle: countLabel,
        fetchSongs: fetchSongs,
      ),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Hero(
              tag: 'artist_art_${artist.id}_${artist.artist}',
              child: ClipOval(
                child: CachedArtwork(
                  id: artist.id,
                  type: ArtworkKind.artist,
                  size: null,
                  decodeSize: 384,
                  borderRadius: 0,
                  placeholderIcon: Icons.person_rounded,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.mediaLabel(artist.artist),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppSizing.font14,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
              letterSpacing: -0.15,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            countLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppSizing.font12,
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
      borderRadius: BorderRadius.circular(AppRadius.card),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.artistRoute, arguments: artist),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: l10n.mediaLabel(artist.artist),
        subtitle: subtitle,
        fetchSongs: fetchSongs,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xsSm,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Container(
              width: AppSizing.size52,
              height: AppSizing.size52,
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
                    size: AppSizing.size52,
                    decodeSize: 160,
                    borderRadius: 0,
                    placeholderIcon: Icons.person_rounded,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.mdSm),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.mediaLabel(artist.artist),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppSizing.font14,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.15,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxsPlus),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppSizing.font12,
                      color: colorScheme.onSurface.withValues(alpha: 0.58),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            QuickPlayButton(
              iconSize: 18,
              padding: const EdgeInsets.all(AppSpacing.xsSm),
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
