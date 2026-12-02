import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class RecentlyAddedPage extends StatefulWidget {
  const RecentlyAddedPage({super.key, this.repository});

  final HomeRepository? repository;

  @override
  State<RecentlyAddedPage> createState() => _RecentlyAddedPageState();
}

class _RecentlyAddedPageState extends State<RecentlyAddedPage> {
  List<SongModel> _songs = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_loadRecentlyAdded());
  }

  Future<void> _loadRecentlyAdded() async {
    final repo =
        widget.repository ??
        (sl.isRegistered<HomeRepository>() ? sl<HomeRepository>() : null);
    if (repo == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    try {
      final songs = List<SongModel>.from(await repo.getSongs())
        ..sort((a, b) => (b.dateAdded ?? 0).compareTo(a.dateAdded ?? 0));
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return ThemedScaffold(
      title: l10n.tr('recentlyAdded'),
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _songs.isEmpty
          ? EmptyStateView(
              icon: Icons.new_releases_rounded,
              title: l10n.tr('noRecentlyAdded'),
              subtitle: l10n.tr('recentlyAddedSub'),
            )
          : RefreshIndicator(
              onRefresh: _loadRecentlyAdded,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.md,
                        AppSpacing.smMd,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_songs.length} ${l10n.tr(_songs.length == 1 ? 'songSingular' : 'songPlural')}',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.smMd),
                          PlayShuffleBar(songs: _songs),
                        ],
                      ),
                    ),
                  ),
                  SliverFixedExtentList(
                    itemExtent: AppSizing.songListExtent,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => RepaintBoundary(
                        child: SongListTile(song: _songs[index], songs: _songs),
                      ),
                      childCount: _songs.length,
                      addAutomaticKeepAlives: false,
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSizing.bottomBarClearance),
                  ),
                ],
              ),
            ),
    );
  }
}
