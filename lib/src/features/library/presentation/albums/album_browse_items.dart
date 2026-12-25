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

class AlbumBrowseCard extends StatelessWidget {
  const AlbumBrowseCard({required this.album, super.key});

  final AlbumModel album;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final l10n = AppLocalizations.of(context);
    final subtitle =
        '${l10n.mediaLabel(album.artist, fallback: l10n.tr('unknown'))} • ${album.numOfSongs} ${l10n.tr(album.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByAlbum(
          album.id,
          groupKey: album.getMap['group_key'] as String?,
        );

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.card),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.albumRoute, arguments: album),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: l10n.mediaLabel(album.album),
        subtitle: subtitle,
        fetchSongs: fetchSongs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Hero(
              tag:
                  'album_art_${album.getMap['group_key'] ?? '${album.id}_${album.album}_${album.artist ?? ''}'}',
              child: CachedArtwork(
                id: album.id,
                type: ArtworkKind.album,
                size: null,
                decodeSize: 384,
                borderRadius: AppRadius.artwork,
                placeholderIcon: Icons.album_rounded,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
            child: Text(
              l10n.mediaLabel(album.album),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppSizing.font14,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
                letterSpacing: -0.15,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxs),
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppSizing.font12,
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
        '${l10n.mediaLabel(album.artist, fallback: l10n.tr('unknown'))} • ${album.numOfSongs} ${l10n.tr(album.numOfSongs == 1 ? 'songSingular' : 'songPlural')}';

    Future<List<SongModel>> fetchSongs() =>
        context.read<LibraryBloc>().repository.getSongsByAlbum(
          album.id,
          groupKey: album.getMap['group_key'] as String?,
        );

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.card),
      onTap: () =>
          Navigator.of(context)
              .pushNamed(AppRouter.albumRoute, arguments: album),
      onLongPress: () => showCollectionActionsSheet(
        context: context,
        title: l10n.mediaLabel(album.album),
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
              width: AppSizing.size54,
              height: AppSizing.size54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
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
                  size: AppSizing.size54,
                  decodeSize: 160,
                  borderRadius: AppRadius.artworkSm,
                  placeholderIcon: Icons.album_rounded,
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
                    l10n.mediaLabel(album.album),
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
