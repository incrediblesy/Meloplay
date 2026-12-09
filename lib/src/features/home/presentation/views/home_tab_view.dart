import 'dart:async';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/shared/layout/primary_tab_header.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';

/// Dedicated local-first Home dashboard surfacing Continue Listening,
/// quick collections, recently played albums, local listening activity,
/// and recently added tracks without making any network requests.
class HomeTabView extends StatefulWidget {
  const HomeTabView({
    super.key,
    required this.scrollController,
    required this.onOpenSettings,
  });

  final ScrollController scrollController;
  final VoidCallback onOpenSettings;

  @override
  State<HomeTabView> createState() => _HomeTabViewState();
}

class _HomeTabViewState extends State<HomeTabView>
    with AutomaticKeepAliveClientMixin {
  List<RecentAlbumEntry> _recentAlbums = const [];
  ListeningStatsSummary? _weekStats;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLocalHighlights());
  }

  Future<void> _loadLocalHighlights() async {
    if (!sl.isRegistered<SongRepository>()) return;
    try {
      final repo = sl<SongRepository>();
      final albums = await repo.getRecentlyPlayedAlbums(limit: 12);
      final week = repo.getListeningStats(ListeningStatsPeriod.week);
      if (!mounted) return;
      setState(() {
        _recentAlbums = albums;
        _weekStats = week;
      });
    } catch (_) {
      // Non-fatal: Home gracefully omits optional history sections.
    }
  }

  String _formatDuration(AppLocalizations l10n, Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes % 60;
    if (hours > 0) {
      return '$hours ${l10n.tr('unitHr')} $mins ${l10n.tr('unitMin')}';
    }
    if (mins > 0) return '$mins ${l10n.tr('unitMin')}';
    return '${d.inSeconds} ${l10n.tr('unitSec')}';
  }

  void _shuffleAll(BuildContext context, List<SongModel> songs) {
    if (songs.isEmpty) return;
    final shuffled = List<SongModel>.from(songs)..shuffle(Random());
    final first = shuffled.first;
    final playerBloc = context.read<PlayerBloc>();
    playerBloc.add(const PlayerSetShuffle(true));
    playerBloc.add(
      PlayerLoadPlaylist(mediaItem: first.toMediaItem(), playlist: shuffled),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context);

    return BlocListener<PlayerBloc, PlayerState>(
      listenWhen: (prev, curr) => prev.currentSong?.id != curr.currentSong?.id,
      listener: (context, _) => unawaited(_loadLocalHighlights()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrimaryTabHeader(
            title: 'Meloplay',
            onOpenSettings: widget.onOpenSettings,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _loadLocalHighlights,
              child: BlocBuilder<HomeBloc, HomeState>(
                builder: (context, homeState) {
                  final recentAdded = List<SongModel>.from(homeState.songs)
                    ..sort(
                      (a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0),
                    );
                  final recentAddedPreview = recentAdded.take(5).toList();

                  return ListView(
                    controller: widget.scrollController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.md,
                      28,
                    ),
                    children: [
                      _buildContinueListeningCard(context, l10n),
                      const SizedBox(height: AppSpacing.md),
                      _buildQuickActions(context, l10n, homeState.songs),
                      if (_weekStats != null &&
                          (_weekStats!.plays > 0 ||
                              _weekStats!.listeningDuration >
                                  Duration.zero)) ...[
                        const SizedBox(height: AppSpacing.md),
                        _buildWeeklyActivityBanner(context, l10n, _weekStats!),
                      ],
                      if (_recentAlbums.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        _sectionHeader(
                          context,
                          l10n.tr('recentlyPlayedAlbums'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SizedBox(
                          height: 158,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: _recentAlbums.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: AppSpacing.smMd),
                            itemBuilder: (context, index) {
                              final entry = _recentAlbums[index];
                              return _RecentAlbumCard(
                                entry: entry,
                                onTap: () {
                                  // Open the album detail page (not just play one song).
                                  AlbumModel? album;
                                  for (final a in homeState.albums) {
                                    if ((entry.albumId > 0 &&
                                            a.id == entry.albumId) ||
                                        a.album.toLowerCase() ==
                                            entry.albumName.toLowerCase()) {
                                      album = a;
                                      break;
                                    }
                                  }
                                  final rep = entry.representativeSong;
                                  album ??= AlbumModel({
                                    '_id': entry.albumId,
                                    'album': entry.albumName,
                                    'artist': entry.artistName,
                                    'artist_id': rep.artistId,
                                    'numsongs': homeState.songs
                                        .where(
                                          (s) =>
                                              s.albumId == entry.albumId &&
                                              entry.albumId > 0,
                                        )
                                        .length,
                                  });
                                  Navigator.of(context).pushNamed(
                                    AppRouter.albumRoute,
                                    arguments: album,
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ],
                      if (recentAddedPreview.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        _sectionHeader(
                          context,
                          l10n.tr('recentlyAdded'),
                          onSeeAll: () =>
                              Navigator.of(context)
                                  .pushNamed(AppRouter.recentlyAddedRoute),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        for (final song in recentAddedPreview)
                          SongListTile(song: song, songs: recentAdded),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContinueListeningCard(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.currentSong?.id != curr.currentSong?.id ||
          prev.isPlaying != curr.isPlaying,
      builder: (context, playerState) {
        final song = playerState.currentSong;
        if (song == null) return const SizedBox.shrink();

        return Material(
          color: ThemeColors.cardSurface(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.card),
            side: BorderSide(
              color: colorScheme.primary.withValues(alpha: 0.28),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              final bloc = context.read<PlayerBloc>();
              bloc.add(playerState.isPlaying ? PlayerPause() : PlayerPlay());
            },
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.smMd),
              child: Row(
                children: [
                  CachedArtwork(
                    id: int.tryParse(song.id) ?? 0,
                    type: ArtworkKind.audio,
                    size: 52,
                    decodeSize: 256,
                    borderRadius: 12,
                  ),
                  const SizedBox(width: AppSpacing.smMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.tr('continueListening'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          song.artist ?? l10n.tr('unknownArtist'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton.tonal(
                    onPressed: () {
                      final bloc = context.read<PlayerBloc>();
                      bloc.add(
                        playerState.isPlaying ? PlayerPause() : PlayerPlay(),
                      );
                    },
                    style: FilledButton.styleFrom(
                      shape: const CircleBorder(),
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                    ),
                    child: Icon(
                      playerState.isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildQuickActions(
    BuildContext context,
    AppLocalizations l10n,
    List<SongModel> songs,
  ) {
    final actions = [
      (
        icon: Icons.shuffle_rounded,
        label: l10n.tr('shuffleAll'),
        color: Theme.of(context).colorScheme.primary,
        onTap: () => _shuffleAll(context, songs),
      ),
      (
        icon: Icons.favorite_rounded,
        label: l10n.tr('favorites'),
        color: const Color(0xFFEC4899),
        onTap: () => Navigator.of(context).pushNamed(AppRouter.favoritesRoute),
      ),
      (
        icon: Icons.history_rounded,
        label: l10n.tr('recentlyPlayed'),
        color: const Color(0xFFF59E0B),
        onTap: () => Navigator.of(context).pushNamed(AppRouter.recentsRoute),
      ),
      (
        icon: Icons.trending_up_rounded,
        label: l10n.tr('mostPlayed'),
        color: const Color(0xFF10B981),
        onTap: () => Navigator.of(context).pushNamed(AppRouter.mostPlayedRoute),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 3.1,
      ),
      itemCount: actions.length,
      itemBuilder: (context, index) {
        final item = actions[index];
        return Material(
          color: ThemeColors.cardSurface(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: ThemeColors.borderColor(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: item.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Icon(item.icon, size: 20, color: item.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWeeklyActivityBanner(
    BuildContext context,
    AppLocalizations l10n,
    ListeningStatsSummary stats,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: ThemeColors.cardSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: ThemeColors.borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).pushNamed(AppRouter.mostPlayedRoute),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                Icons.bar_chart_rounded,
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${l10n.tr('listeningActivity')} (${l10n.tr('periodWeek')})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${_formatDuration(l10n, stats.listeningDuration)} • ${stats.plays}×',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(
    BuildContext context,
    String title, {
    VoidCallback? onSeeAll,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        if (onSeeAll != null)
          TextButton(onPressed: onSeeAll, child: Text(l10n.tr('seeAll'))),
      ],
    );
  }
}

class _RecentAlbumCard extends StatelessWidget {
  const _RecentAlbumCard({required this.entry, required this.onTap});

  final RecentAlbumEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 112,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CachedArtwork(
              id: entry.representativeSong.id,
              type: ArtworkKind.audio,
              size: 112,
              decodeSize: 320,
              borderRadius: 14,
            ),
            const SizedBox(height: 6),
            Text(
              entry.albumName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            Text(
              entry.artistName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
