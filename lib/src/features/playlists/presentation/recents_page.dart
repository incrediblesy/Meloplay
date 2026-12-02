import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/app_dialog.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/recents/recents_bloc.dart';

class RecentsPage extends StatefulWidget {
  const RecentsPage({super.key});

  @override
  State<RecentsPage> createState() => _RecentsPageState();
}

class _RecentsPageState extends State<RecentsPage> {
  @override
  void initState() {
    super.initState();
    context.read<RecentsBloc>().add(FetchRecents());
  }

  Future<void> _confirmClearHistory() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: l10n.tr('clearHistory'),
      message: l10n.tr('clearHistoryMsg'),
      confirmLabel: l10n.tr('clear'),
      isDestructive: true,
      icon: Icons.delete_sweep_rounded,
    );
    if (!confirmed || !mounted) return;
    context.read<RecentsBloc>().add(ClearRecents());
    AppSnackBar.show(context, l10n.tr('clearHistory'));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return ThemedScaffold(
      title: l10n.tr('recentlyPlayed'),
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      actions: [
        BlocBuilder<RecentsBloc, RecentsState>(
          builder: (context, state) {
            if (state is! RecentsLoaded || state.songs.isEmpty) {
              return const SizedBox.shrink();
            }
            return IconButton(
              icon: const Icon(Icons.delete_sweep_rounded),
              tooltip: AppLocalizations.of(context).tr('clearHistory'),
              onPressed: _confirmClearHistory,
            );
          },
        ),
      ],
      body: BlocListener<PlayerBloc, PlayerState>(
        listenWhen: (prev, curr) => prev.currentSong?.id != curr.currentSong?.id,
        listener: (context, _) {
          context.read<RecentsBloc>().add(FetchRecents());
        },
        child: BlocBuilder<RecentsBloc, RecentsState>(
          builder: (context, state) {
            if (state is RecentsLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is! RecentsLoaded) {
              return const SizedBox.shrink();
            }

            final songs = state.songs;
            if (songs.isEmpty) {
              return EmptyStateView(
                icon: Icons.history_rounded,
                title: l10n.tr('noListeningHistory'),
                subtitle: l10n.tr('recentsSub'),
              );
            }

            return RefreshIndicator(
              onRefresh: () async {
                context.read<RecentsBloc>().add(FetchRecents());
              },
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
                      child: PlayShuffleBar(songs: songs),
                    ),
                  ),
                  SliverFixedExtentList(
                    itemExtent: AppSizing.songListExtent,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => RepaintBoundary(
                        child: SongListTile(song: songs[index], songs: songs),
                      ),
                      childCount: songs.length,
                      addAutomaticKeepAlives: false,
                    ),
                  ),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: AppSizing.bottomBarClearance),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
