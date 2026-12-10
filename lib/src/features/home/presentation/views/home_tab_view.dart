import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/helpers/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/shared/layout/primary_tab_header.dart';
import 'package:meloplay/src/core/shared/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';

/// Default Home section IDs in canonical display order.
const List<String> defaultHomeSectionOrder = [
  'hero',
  'shortcuts',
  'activity',
  'recentAlbums',
  'pinnedPlaylists',
  'recentlyAdded',
];

String _homeSectionLabel(AppLocalizations l10n, String id) {
  return switch (id) {
    'hero' => l10n.tr('continueListening'),
    'shortcuts' => l10n.tr('shuffleAll'),
    'activity' => l10n.tr('listeningActivity'),
    'recentAlbums' => l10n.tr('recentlyPlayedAlbums'),
    'pinnedPlaylists' => l10n.tr('pinnedPlaylists'),
    'recentlyAdded' => l10n.tr('recentlyAdded'),
    _ => id,
  };
}

/// Interactive bottom sheet to reorder and toggle Home dashboard sections.
Future<void> showCustomizeHomeSheet(
  BuildContext context, {
  VoidCallback? onChanged,
}) {
  final l10n = AppLocalizations.of(context);
  final storage = sl.isRegistered<AppStorage>() ? sl<AppStorage>() : null;

  final rawOrder = storage?.getNullable<List<dynamic>>(
    HiveBox.homeSectionsOrderKey,
  );
  final rawHidden = storage?.getNullable<List<dynamic>>(
    HiveBox.homeHiddenSectionsKey,
  );
  final order = <String>[];
  if (rawOrder != null) {
    for (final item in rawOrder) {
      final id = item.toString();
      if (defaultHomeSectionOrder.contains(id) && !order.contains(id)) {
        order.add(id);
      }
    }
  }
  for (final fallback in defaultHomeSectionOrder) {
    if (!order.contains(fallback)) order.add(fallback);
  }
  final hidden = rawHidden != null
      ? rawHidden.map((e) => e.toString()).toSet()
      : <String>{};

  Future<void> persist() async {
    if (storage != null) {
      await storage.setValue(
        HiveBox.homeSectionsOrderKey,
        List<String>.from(order),
      );
      await storage.setValue(HiveBox.homeHiddenSectionsKey, hidden.toList());
    }
    onChanged?.call();
  }

  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('homeCustomize'),
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;
      return StatefulBuilder(
        builder: (context, setModalState) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  itemCount: order.length,
                  onReorderItem: (oldIndex, newIndex) {
                    setModalState(() {
                      final moved = order.removeAt(oldIndex);
                      order.insert(newIndex, moved);
                    });
                    unawaited(persist());
                  },
                  itemBuilder: (context, index) {
                    final id = order[index];
                    final isVisible = !hidden.contains(id);
                    return Container(
                      key: ValueKey('home_section_$id'),
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: ThemeColors.surfaceSubtle(context),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Row(
                        children: [
                          ReorderableDragStartListener(
                            index: index,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 12,
                              ),
                              child: Icon(
                                Icons.drag_handle_rounded,
                                size: 20,
                                color: ThemeColors.onSurfaceMuted(context),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              _homeSectionLabel(l10n, id),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: isVisible
                                    ? colorScheme.onSurface
                                    : ThemeColors.onSurfaceMuted(context),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: index > 0
                                ? () {
                                    setModalState(() {
                                      final moved = order.removeAt(index);
                                      order.insert(index - 1, moved);
                                    });
                                    unawaited(persist());
                                  }
                                : null,
                            icon: const Icon(
                              Icons.keyboard_arrow_up_rounded,
                              size: 20,
                            ),
                            tooltip: l10n.tr('moveUp'),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                          ),
                          IconButton(
                            onPressed: index < order.length - 1
                                ? () {
                                    setModalState(() {
                                      final moved = order.removeAt(index);
                                      order.insert(index + 1, moved);
                                    });
                                    unawaited(persist());
                                  }
                                : null,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 20,
                            ),
                            tooltip: l10n.tr('moveDown'),
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 32,
                              height: 32,
                            ),
                          ),
                          Switch(
                            value: isVisible,
                            onChanged: (value) {
                              if (!value && hidden.length >= order.length - 1) {
                                return;
                              }
                              setModalState(() {
                                if (value) {
                                  hidden.remove(id);
                                } else {
                                  hidden.add(id);
                                }
                              });
                              unawaited(persist());
                            },
                          ),
                          const SizedBox(width: 6),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () {
                    setModalState(() {
                      order
                        ..clear()
                        ..addAll(defaultHomeSectionOrder);
                      hidden.clear();
                    });
                    unawaited(persist());
                  },
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: Text(l10n.tr('resetToDefault')),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Dedicated local-first Home dashboard surfacing Continue Listening,
/// quick collections, listening activity chart, recently played albums,
/// pinned playlists, and recently added tracks (U02).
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
  List<Playlist> _pinnedPlaylists = const [];
  ListeningStatsPeriod _activityPeriod = ListeningStatsPeriod.week;
  ListeningStatsSummary _activitySummary = const ListeningStatsSummary(
    period: ListeningStatsPeriod.week,
    listeningDuration: Duration.zero,
    plays: 0,
  );
  List<DailyListeningEntry> _activitySeries = const [];
  StreamSubscription<void>? _statsSub;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    if (sl.isRegistered<SongRepository>()) {
      _statsSub = sl<SongRepository>().statsStream.listen((_) {
        if (mounted) unawaited(_loadLocalHighlights());
      });
    }
    unawaited(_loadLocalHighlights());
  }

  @override
  void dispose() {
    _statsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadLocalHighlights() async {
    try {
      List<RecentAlbumEntry> albums = const [];
      ListeningStatsSummary summary = ListeningStatsSummary(
        period: _activityPeriod,
        listeningDuration: Duration.zero,
        plays: 0,
      );
      List<DailyListeningEntry> series = const [];
      if (sl.isRegistered<SongRepository>()) {
        final repo = sl<SongRepository>();
        albums = await repo.getRecentlyPlayedAlbums(limit: 12);
        summary = repo.getListeningStats(_activityPeriod);
        series = repo.getListeningDailySeries(_activityPeriod);
      }

      List<Playlist> pinned = const [];
      if (sl.isRegistered<PlaylistDB>()) {
        pinned = await sl<PlaylistDB>().getPinnedPlaylists();
      }

      if (!mounted) return;
      setState(() {
        _recentAlbums = albums;
        _pinnedPlaylists = pinned;
        _activitySummary = summary;
        _activitySeries = series;
      });
    } catch (_) {
      // Non-fatal: Home gracefully omits optional history sections.
    }
  }

  List<String> _resolvedSectionOrder() {
    if (!sl.isRegistered<AppStorage>()) return defaultHomeSectionOrder;
    final storage = sl<AppStorage>();
    final rawOrder = storage.getNullable<List<dynamic>>(
      HiveBox.homeSectionsOrderKey,
    );
    final rawHidden = storage.getNullable<List<dynamic>>(
      HiveBox.homeHiddenSectionsKey,
    );
    final hidden = rawHidden != null
        ? rawHidden.map((e) => e.toString()).toSet()
        : <String>{};

    final validSet = defaultHomeSectionOrder.toSet();
    final ordered = <String>[];
    if (rawOrder != null) {
      for (final item in rawOrder) {
        final id = item.toString();
        if (validSet.contains(id) && !ordered.contains(id)) {
          ordered.add(id);
        }
      }
    }
    for (final fallback in defaultHomeSectionOrder) {
      if (!ordered.contains(fallback)) ordered.add(fallback);
    }

    final visible = ordered.where((id) => !hidden.contains(id)).toList();
    return visible.isNotEmpty ? visible : defaultHomeSectionOrder;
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
    final sections = _resolvedSectionOrder();

    return MultiBlocListener(
      listeners: [
        BlocListener<PlayerBloc, PlayerState>(
          listenWhen: (prev, curr) =>
              prev.currentSong?.id != curr.currentSong?.id,
          listener: (context, _) => unawaited(_loadLocalHighlights()),
        ),
        BlocListener<PlaylistsCubit, PlaylistsState>(
          listener: (context, _) => unawaited(_loadLocalHighlights()),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PrimaryTabHeader(
            title: 'Meloplay',
            onOpenSettings: widget.onOpenSettings,
            trailingAction: IconButton(
              icon: const Icon(Icons.tune_rounded, size: 21),
              tooltip: l10n.tr('homeCustomize'),
              onPressed: () => showCustomizeHomeSheet(
                context,
                onChanged: () {
                  if (mounted) setState(() {});
                },
              ),
            ),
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

                  final widgets = <Widget>[];
                  for (final sectionId in sections) {
                    final section = switch (sectionId) {
                      'hero' => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: _buildContinueListeningCard(
                          context,
                          l10n,
                          homeState.songs,
                        ),
                      ),
                      'shortcuts' => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: _buildQuickActions(
                          context,
                          l10n,
                          homeState.songs,
                        ),
                      ),
                      'activity' => Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        child: _buildActivitySection(context, l10n),
                      ),
                      'recentAlbums' =>
                        _recentAlbums.isEmpty
                            ? null
                            : _buildRecentAlbumsSection(
                                context,
                                l10n,
                                homeState,
                              ),
                      'pinnedPlaylists' =>
                        _pinnedPlaylists.isEmpty
                            ? null
                            : _buildPinnedPlaylistsSection(context, l10n),
                      'recentlyAdded' =>
                        recentAddedPreview.isEmpty
                            ? null
                            : _buildRecentlyAddedSection(
                                context,
                                l10n,
                                recentAdded,
                                recentAddedPreview,
                              ),
                      _ => null,
                    };
                    if (section != null) {
                      if (widgets.isNotEmpty) {
                        widgets.add(const SizedBox(height: AppSpacing.md));
                      }
                      widgets.add(section);
                    }
                  }

                  return ListView(
                    controller: widget.scrollController,
                    physics: const AlwaysScrollableScrollPhysics(
                      parent: BouncingScrollPhysics(),
                    ),
                    padding: const EdgeInsets.fromLTRB(
                      0,
                      AppSpacing.sm,
                      0,
                      AppSpacing.xl,
                    ),
                    children: widgets,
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
    List<SongModel> librarySongs,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.currentSong?.id != curr.currentSong?.id ||
          prev.isPlaying != curr.isPlaying,
      builder: (context, playerState) {
        final song = playerState.currentSong;
        if (song == null) {
          return Material(
            color: ThemeColors.surfaceSubtle(context),
            borderRadius: BorderRadius.circular(AppRadius.card),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                if (librarySongs.isNotEmpty) {
                  _shuffleAll(context, librarySongs);
                } else {
                  Navigator.of(context).pushNamed(AppRouter.scanRoute);
                }
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 88),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Icon(
                          librarySongs.isNotEmpty
                              ? Icons.play_circle_fill_rounded
                              : Icons.library_music_outlined,
                          color: colorScheme.primary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.smMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              librarySongs.isNotEmpty
                                  ? l10n.tr('shuffleAll')
                                  : l10n.tr('noSongsFound'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              librarySongs.isNotEmpty
                                  ? l10n.tr('continueListening')
                                  : l10n.tr('scanMusic'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: ThemeColors.onSurfaceMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: ThemeColors.onSurfaceMuted(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final baseSurface = ThemeColors.surfaceSubtle(context);
        final scrimBase = Theme.of(context).scaffoldBackgroundColor;
        final songId = int.tryParse(song.id) ?? 0;

        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Material(
            color: baseSurface,
            child: InkWell(
              onTap: () => showPlayerSheet(context),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Opacity(
                        opacity: isDark ? 0.42 : 0.24,
                        child: CachedArtwork(
                          id: songId,
                          type: ArtworkKind.audio,
                          size: 200,
                          decodeSize: 128,
                          borderRadius: 0,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.alphaBlend(
                              colorScheme.primary.withValues(
                                alpha: isDark ? 0.14 : 0.08,
                              ),
                              scrimBase.withValues(alpha: isDark ? 0.58 : 0.76),
                            ),
                            scrimBase.withValues(alpha: isDark ? 0.80 : 0.88),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.42 : 0.16,
                                ),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: CachedArtwork(
                            id: songId,
                            type: ArtworkKind.audio,
                            size: 74,
                            decodeSize: 256,
                            borderRadius: AppRadius.md,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.tr('continueListening'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                  color: colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                song.artist ?? l10n.tr('unknownArtist'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ThemeColors.onSurfaceMuted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: () {
                            final bloc = context.read<PlayerBloc>();
                            bloc.add(
                              playerState.isPlaying
                                  ? PlayerPause()
                                  : PlayerPlay(),
                            );
                          },
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            minimumSize: const Size(46, 46),
                            padding: EdgeInsets.zero,
                          ),
                          child: Icon(
                            playerState.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 24,
                          ),
                        ),
                      ],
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
        enabled: songs.isNotEmpty,
        onTap: () => _shuffleAll(context, songs),
      ),
      (
        icon: Icons.favorite_rounded,
        label: l10n.tr('favorites'),
        color: const Color(0xFFEC4899),
        enabled: true,
        onTap: () => Navigator.of(context).pushNamed(AppRouter.favoritesRoute),
      ),
      (
        icon: Icons.history_rounded,
        label: l10n.tr('recentlyPlayed'),
        color: const Color(0xFFF59E0B),
        enabled: true,
        onTap: () => Navigator.of(context).pushNamed(AppRouter.recentsRoute),
      ),
      (
        icon: Icons.trending_up_rounded,
        label: l10n.tr('mostPlayed'),
        color: const Color(0xFF10B981),
        enabled: true,
        onTap: () => Navigator.of(context).pushNamed(AppRouter.mostPlayedRoute),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: 46,
      ),
      itemCount: actions.length,
      itemBuilder: (context, index) {
        final item = actions[index];
        return Material(
          color: ThemeColors.surfaceSubtle(context),
          borderRadius: BorderRadius.circular(AppRadius.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: item.enabled ? item.onTap : null,
            child: Opacity(
              opacity: item.enabled ? 1.0 : 0.45,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(item.icon, size: 20, color: item.color),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActivitySection(BuildContext context, AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasActivity =
        _activitySummary.plays > 0 ||
        _activitySummary.listeningDuration > Duration.zero;
    final maxSec = _activitySeries.fold<int>(
      0,
      (prev, e) => max(prev, e.seconds),
    );
    final denom = maxSec > 0 ? maxSec : 1;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: ThemeColors.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.tr('listeningActivity'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppSizing.sectionTitle,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              PopupMenuButton<ListeningStatsPeriod>(
                initialValue: _activityPeriod,
                onSelected: (next) {
                  setState(() => _activityPeriod = next);
                  unawaited(_loadLocalHighlights());
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: ListeningStatsPeriod.day,
                    child: Text(l10n.tr('periodToday')),
                  ),
                  PopupMenuItem(
                    value: ListeningStatsPeriod.week,
                    child: Text(l10n.tr('period7Days')),
                  ),
                  PopupMenuItem(
                    value: ListeningStatsPeriod.month,
                    child: Text(l10n.tr('period30Days')),
                  ),
                  PopupMenuItem(
                    value: ListeningStatsPeriod.allTime,
                    child: Text(l10n.tr('periodAllTime')),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        switch (_activityPeriod) {
                          ListeningStatsPeriod.day => l10n.tr('periodToday'),
                          ListeningStatsPeriod.week => l10n.tr('period7Days'),
                          ListeningStatsPeriod.month => l10n.tr('period30Days'),
                          ListeningStatsPeriod.allTime => l10n.tr(
                            'periodAllTime',
                          ),
                        },
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smMd),
          if (!hasActivity)
            Text(
              l10n.tr('noListeningActivityYet'),
              style: TextStyle(
                fontSize: 13,
                color: ThemeColors.onSurfaceMuted(context),
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatDuration(
                          l10n,
                          _activitySummary.listeningDuration,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        l10n.tr('listeningTime'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_activitySummary.plays}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        l10n.tr('totalPlays'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_activitySeries.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.smMd),
              SizedBox(
                height: 44,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final entry in _activitySeries)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Container(
                            height: entry.seconds == 0
                                ? 4
                                : 6 +
                                      (entry.seconds / denom).clamp(0.0, 1.0) *
                                          34,
                            decoration: BoxDecoration(
                              color: entry.seconds == 0
                                  ? ThemeColors.dividerSubtle(context)
                                  : colorScheme.primary.withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.sm),
          Divider(height: 1, color: ThemeColors.dividerSubtle(context)),
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            onTap: () =>
                Navigator.of(context)
                    .pushNamed(AppRouter.listeningInsightsRoute),
            child: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.tr('viewInsights'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentAlbumsSection(
    BuildContext context,
    AppLocalizations l10n,
    HomeState homeState,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(context, l10n.tr('recentlyPlayedAlbums')),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 164,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: _recentAlbums.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.smMd),
            itemBuilder: (context, index) {
              final entry = _recentAlbums[index];
              return _RecentAlbumCard(
                entry: entry,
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
                    if (entry.groupKey.isNotEmpty) 'group_key': entry.groupKey,
                    'numsongs': homeState.songs
                        .where(
                          (s) =>
                              s.albumId == entry.albumId && entry.albumId > 0,
                        )
                        .length,
                  });
                  Navigator.of(context)
                      .pushNamed(AppRouter.albumRoute, arguments: album);
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPinnedPlaylistsSection(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(context, l10n.tr('pinnedPlaylists')),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: _pinnedPlaylists.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.smMd),
            itemBuilder: (context, index) {
              final p = _pinnedPlaylists[index];
              return SizedBox(
                width: 170,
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
                                size: 16,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  p.playlist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            p.isSmart
                                ? l10n.tr('newSmartPlaylist')
                                : l10n.tr('songsCount', {
                                    'count': p.numOfSongs,
                                  }),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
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

  Widget _buildRecentlyAddedSection(
    BuildContext context,
    AppLocalizations l10n,
    List<SongModel> allRecentAdded,
    List<SongModel> preview,
  ) {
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
                fontSize: 18,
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
}

class _RecentAlbumCard extends StatelessWidget {
  const _RecentAlbumCard({required this.entry, required this.onTap});

  final RecentAlbumEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 120,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.card),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CachedArtwork(
              id: entry.representativeSong.id,
              type: ArtworkKind.audio,
              size: 120,
              decodeSize: 320,
              borderRadius: AppRadius.md,
            ),
            const SizedBox(height: 6),
            Text(
              entry.albumName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
            Text(
              entry.artistName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: ThemeColors.onSurfaceMuted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
