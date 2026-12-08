import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/sheets/app_dialog.dart';
import 'package:meloplay/src/core/shared/layout/empty_state_view.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/import_m3u_sheet.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/playlist_tile.dart';
import 'package:meloplay/src/features/home/presentation/widgets/quick_collection_card.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';

class PlaylistsView extends StatefulWidget {
  const PlaylistsView({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  State<PlaylistsView> createState() => _PlaylistsViewState();
}

class _PlaylistsViewState extends State<PlaylistsView> {
  List<Playlist> _playlists = [];

  @override
  void initState() {
    super.initState();
    _loadPlaylists();
  }

  Future<void> _loadPlaylists() {
    return context.read<PlaylistsCubit>().queryPlaylists();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _loadPlaylists,
      child: CustomScrollView(
        controller: widget.scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            sliver: SliverToBoxAdapter(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final l10n = AppLocalizations.of(context);
                  final cards = [
                    QuickCollectionCard(
                      title: l10n.tr('likedSongs'),
                      subtitle: l10n.tr('favoritesSub'),
                      icon: Icons.favorite_rounded,
                      accent: const Color(0xFFEF4444),
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(AppRouter.favoritesRoute),
                    ),
                    QuickCollectionCard(
                      title: l10n.tr('recents'),
                      subtitle: l10n.tr('recentsSub'),
                      icon: Icons.history_rounded,
                      accent: const Color(0xFFF59E0B),
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(AppRouter.recentsRoute),
                    ),
                    QuickCollectionCard(
                      title: l10n.tr('mostPlayed'),
                      subtitle: l10n.tr('mostPlayedSub'),
                      icon: Icons.trending_up_rounded,
                      accent: const Color(0xFF10B981),
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(AppRouter.mostPlayedRoute),
                    ),
                    QuickCollectionCard(
                      title: l10n.tr('recentlyAdded'),
                      subtitle: l10n.tr('recentlyAddedSub'),
                      icon: Icons.new_releases_rounded,
                      accent: const Color(0xFF3B82F6),
                      onTap: () =>
                          Navigator.of(context)
                              .pushNamed(AppRouter.recentlyAddedRoute),
                    ),
                  ];
                  if (constraints.maxWidth >= 720) {
                    return Row(
                      children: [
                        for (var i = 0; i < cards.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(child: cards[i]),
                        ],
                      ],
                    );
                  }
                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: cards[0]),
                          const SizedBox(width: 10),
                          Expanded(child: cards[1]),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: cards[2]),
                          const SizedBox(width: 10),
                          Expanded(child: cards[3]),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            sliver: SliverToBoxAdapter(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  Text(
                    AppLocalizations.of(context).tr('yourPlaylists'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                      letterSpacing: -0.2,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: _showImportM3uSheet,
                        icon: const Icon(Icons.file_open_outlined, size: 17),
                        label: Text(
                          AppLocalizations.of(context).tr('importLabel'),
                        ),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonalIcon(
                        onPressed: _showCreatePlaylistDialog,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(
                          AppLocalizations.of(context).tr('newLabel'),
                        ),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          BlocConsumer<PlaylistsCubit, PlaylistsState>(
            listener: (context, state) {
              if (state is PlaylistsLoaded) {
                _playlists = state.playlists;
              } else if (state is PlaylistUpdated) {
                _loadPlaylists();
              } else if (state is PlaylistsError) {
                AppSnackBar.show(context, state.message, isError: true);
              }
            },
            builder: (context, state) {
              if (state is PlaylistsLoading && _playlists.isEmpty) {
                return const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final list = state is PlaylistsLoaded
                  ? state.playlists
                  : _playlists;

              if (list.isEmpty) {
                final l10n = AppLocalizations.of(context);
                return SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyStateView(
                    icon: Icons.queue_music_rounded,
                    title: l10n.tr('noPlaylists'),
                    subtitle: l10n.tr('noPlaylistsSub'),
                  ),
                );
              }

              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(8, 0, 4, 24),
                sliver: SliverList.builder(
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final playlist = list[index];
                    return PlaylistTile(
                      playlist: playlist,
                      onTap: () async {
                        await Navigator.of(context).pushNamed(
                          AppRouter.playlistDetailsRoute,
                          arguments: playlist,
                        );
                        if (mounted) await _loadPlaylists();
                      },
                      onRename: () => _showRenamePlaylistDialog(playlist),
                      onDelete: () => _showDeleteConfirmationDialog(playlist),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showCreatePlaylistDialog() async {
    final l10n = AppLocalizations.of(context);
    final name = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('newPlaylist'),
      hintText: l10n.tr('playlistName'),
      confirmLabel: l10n.tr('create'),
    );
    if (name == null || !mounted) return;
    final cubit = context.read<PlaylistsCubit>();
    await cubit.createPlaylist(name);
    if (mounted && cubit.state is! PlaylistsError) {
      AppSnackBar.show(context, '${l10n.tr('created')} "$name"');
    }
  }

  Future<void> _showImportM3uSheet() {
    final l10n = AppLocalizations.of(context);
    return showAppBottomSheet<void>(
      context: context,
      title: l10n.tr('importM3u'),
      subtitle: l10n.tr('importM3uSub'),
      builder: (_) => ImportM3uSheetContent(parentContext: context),
    );
  }

  Future<void> _showRenamePlaylistDialog(Playlist playlist) async {
    final l10n = AppLocalizations.of(context);
    final name = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('renamePlaylist'),
      hintText: l10n.tr('playlistName'),
      initialValue: playlist.playlist,
      confirmLabel: l10n.tr('save'),
    );
    if (name == null || !mounted) return;
    final cubit = context.read<PlaylistsCubit>();
    await cubit.renamePlaylist(playlist.id, name);
    if (mounted && cubit.state is! PlaylistsError) {
      AppSnackBar.show(context, '${l10n.tr('renamedTo')} "$name"');
    }
  }

  Future<void> _showDeleteConfirmationDialog(Playlist playlist) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: l10n.tr('deletePlaylist'),
      message: '${l10n.tr('delete')} "${playlist.playlist}"?',
      confirmLabel: l10n.tr('delete'),
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;
    final cubit = context.read<PlaylistsCubit>();
    await cubit.deletePlaylist(playlist.id);
    if (mounted && cubit.state is! PlaylistsError) {
      AppSnackBar.show(context, '${l10n.tr('deleted')} "${playlist.playlist}"');
    }
  }
}
