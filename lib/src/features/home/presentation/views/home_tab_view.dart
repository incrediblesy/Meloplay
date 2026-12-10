import 'dart:async';
import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/shared/presentation/layout/primary_tab_header.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/home/bloc/home_dashboard/home_dashboard_cubit.dart';
import 'package:meloplay/src/features/home/bloc/home_dashboard/home_dashboard_state.dart';
import 'package:meloplay/src/features/home/presentation/widgets/home_dashboard_sections.dart';
import 'package:meloplay/src/features/home/presentation/widgets/home_activity_section.dart';
import 'package:meloplay/src/features/home/presentation/widgets/home_featured_sections.dart';
import 'package:meloplay/src/features/home/presentation/widgets/customize_home_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';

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
  late final HomeDashboardCubit _dashboardCubit;
  List<SongModel>? _recentAddedSource;
  List<SongModel> _recentAddedCache = const [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _dashboardCubit = HomeDashboardCubit(
      songRepository: sl.isRegistered<SongRepository>()
          ? sl<SongRepository>()
          : null,
      playlistDB: sl.isRegistered<PlaylistDB>() ? sl<PlaylistDB>() : null,
      storage: sl.isRegistered<AppStorage>() ? sl<AppStorage>() : null,
    );
    unawaited(_dashboardCubit.refresh());
  }

  @override
  void dispose() {
    unawaited(_dashboardCubit.close());
    super.dispose();
  }

  List<SongModel> _recentAddedFor(List<SongModel> songs) {
    if (identical(_recentAddedSource, songs)) return _recentAddedCache;
    _recentAddedSource = songs;
    _recentAddedCache = List<SongModel>.of(songs)
      ..sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));
    return _recentAddedCache;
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

    return BlocProvider<HomeDashboardCubit>.value(
      value: _dashboardCubit,
      child: MultiBlocListener(
        listeners: [
          BlocListener<PlayerBloc, PlayerState>(
            listenWhen: (prev, curr) =>
                prev.currentSong?.id != curr.currentSong?.id,
            listener: (context, _) => unawaited(_dashboardCubit.refresh()),
          ),
          BlocListener<PlaylistsCubit, PlaylistsState>(
            listener: (context, _) => unawaited(_dashboardCubit.refresh()),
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
                  onChanged: () => unawaited(_dashboardCubit.refresh()),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _dashboardCubit.refresh,
                child: BlocBuilder<HomeDashboardCubit, HomeDashboardState>(
                  builder: (context, dashboardState) =>
                      BlocBuilder<LibraryBloc, LibraryState>(
                        builder: (context, homeState) {
                          final recentAdded = _recentAddedFor(homeState.songs);
                          final recentAddedPreview = recentAdded
                              .take(5)
                              .toList();

                          final widgets = <Widget>[];
                          for (final sectionId in dashboardState.sectionOrder) {
                            final section = switch (sectionId) {
                              'hero' => Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                                child: _buildContinueListeningCard(
                                  homeState.songs,
                                ),
                              ),
                              'shortcuts' => Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                                child: _buildQuickActions(homeState.songs),
                              ),
                              'activity' => Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                                child: _buildActivitySection(dashboardState),
                              ),
                              'recentAlbums' =>
                                dashboardState.recentAlbums.isEmpty
                                    ? null
                                    : HomeRecentAlbumsSection(
                                        entries: dashboardState.recentAlbums,
                                        homeState: homeState,
                                      ),
                              'pinnedPlaylists' =>
                                dashboardState.pinnedPlaylists.isEmpty
                                    ? null
                                    : HomePinnedPlaylistsSection(
                                        playlists:
                                            dashboardState.pinnedPlaylists,
                                      ),
                              'recentlyAdded' =>
                                recentAddedPreview.isEmpty
                                    ? null
                                    : HomeRecentlyAddedSection(
                                        allRecentAdded: recentAdded,
                                        preview: recentAddedPreview,
                                      ),
                              _ => null,
                            };
                            if (section != null) {
                              if (widgets.isNotEmpty) {
                                widgets.add(
                                  const SizedBox(height: AppSpacing.md),
                                );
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
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContinueListeningCard(List<SongModel> songs) =>
      HomeContinueListeningCard(
        librarySongs: songs,
        onShuffleAll: (librarySongs) => _shuffleAll(context, librarySongs),
      );

  Widget _buildQuickActions(List<SongModel> songs) => HomeQuickActions(
    songs: songs,
    onShuffleAll: () => _shuffleAll(context, songs),
  );

  Widget _buildActivitySection(HomeDashboardState state) => HomeActivitySection(
    period: state.activityPeriod,
    summary: state.activitySummary,
    series: state.activitySeries,
    onPeriodChanged: _dashboardCubit.setActivityPeriod,
  );
}
