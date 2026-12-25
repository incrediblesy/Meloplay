import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';

class HomeRecentAlbumsSection extends StatelessWidget {
  const HomeRecentAlbumsSection({
    super.key,
    required this.entries,
    required this.homeState,
  });

  final List<RecentAlbumEntry> entries;
  final LibraryState homeState;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(context, l10n.tr('recentlyPlayedAlbums')),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context);
            final cardWidth = (constraints.maxWidth * 0.38)
                .clamp(128.0, 176.0)
                .toDouble();
            final railHeight =
                cardWidth + scale.scale(13) + scale.scale(11.5) + 18;
            return SizedBox(
              height: math.max(164.0, railHeight).toDouble(),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                itemCount: entries.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppSpacing.smMd),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  return _RecentAlbumCard(
                    entry: entry,
                    width: cardWidth,
                    onTap: () {
                      AlbumModel? album;
                      if (entry.groupKey.isNotEmpty) {
                        for (final a in homeState.albums) {
                          if (a.getMap['group_key'] == entry.groupKey) {
                            album = a;
                            break;
                          }
                        }
                      }
                      if (album == null) {
                        for (final a in homeState.albums) {
                          if ((entry.albumId > 0 && a.id == entry.albumId) ||
                              (a.album.toLowerCase() ==
                                      entry.albumName.toLowerCase() &&
                                  (a.artist ?? '').toLowerCase() ==
                                      entry.artistName.toLowerCase())) {
                            album = a;
                            break;
                          }
                        }
                      }
                      final rep = entry.representativeSong;
                      album ??= AlbumModel({
                        '_id': entry.albumId,
                        'album': entry.albumName,
                        'artist': entry.artistName,
                        'artist_id': rep.artistId,
                        if (entry.groupKey.isNotEmpty)
                          'group_key': entry.groupKey,
                        'numsongs': homeState.songs
                            .where(
                              (s) =>
                                  s.albumId == entry.albumId &&
                                  entry.albumId > 0,
                            )
                            .length,
                      });
                      Navigator.of(context)
                          .pushNamed(AppRouter.albumRoute, arguments: album);
                    },
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }
}

class HomePinnedPlaylistsSection extends StatelessWidget {
  const HomePinnedPlaylistsSection({super.key, required this.playlists});

  final List<Playlist> playlists;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(context, l10n.tr('pinnedPlaylists')),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: AppSizing.size82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: playlists.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.smMd),
            itemBuilder: (context, index) {
              final p = playlists[index];
              return SizedBox(
                width: AppSizing.size170,
                child: Material(
                  color: ThemeColors.surfaceSubtle(context),
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(
                      context,
                    ).pushNamed(AppRouter.playlistDetailsRoute, arguments: p),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.smMd),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Icon(
                                p.isSmart
                                    ? Icons.auto_awesome_rounded
                                    : Icons.queue_music_rounded,
                                size: AppSizing.size16,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: AppSpacing.xsSm),
                              Expanded(
                                child: Text(
                                  p.playlist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: AppSizing.font13,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            p.isSmart
                                ? l10n.tr('newSmartPlaylist')
                                : l10n.tr('songsCount', {
                                    'count': p.numOfSongs,
                                  }),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: AppSizing.font12,
                              color: ThemeColors.onSurfaceMuted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class HomeRecentlyAddedSection extends StatelessWidget {
  const HomeRecentlyAddedSection({
    super.key,
    required this.allRecentAdded,
    required this.preview,
  });

  final List<SongModel> allRecentAdded;
  final List<SongModel> preview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          context,
          l10n.tr('recentlyAdded'),
          onSeeAll: () =>
              Navigator.of(context).pushNamed(AppRouter.recentlyAddedRoute),
        ),
        const SizedBox(height: AppSpacing.xs),
        for (final song in preview)
          SongListTile(song: song, songs: allRecentAdded),
      ],
    );
  }
}

Widget _sectionHeader(
  BuildContext context,
  String title, {
  VoidCallback? onSeeAll,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  final l10n = AppLocalizations.of(context);
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppSizing.font18,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        if (onSeeAll != null)
          TextButton(onPressed: onSeeAll, child: Text(l10n.tr('seeAll'))),
      ],
    ),
  );
}

class _RecentAlbumCard extends StatelessWidget {
  const _RecentAlbumCard({
    required this.entry,
    required this.width,
    required this.onTap,
  });

  final RecentAlbumEntry entry;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CachedArtwork(
              id: entry.representativeSong.id,
              type: ArtworkKind.audio,
              size: width,
              decodeSize: 320,
              borderRadius: AppRadius.md,
            ),
            const SizedBox(height: AppSpacing.xsSm),
            Text(
              entry.albumName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppSizing.font13,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            Text(
              entry.artistName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppSizing.font11,
                color: ThemeColors.onSurfaceMuted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
