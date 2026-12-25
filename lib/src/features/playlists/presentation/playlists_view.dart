import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/shared/presentation/widgets/quick_collection_card.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/import_m3u_sheet.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/playlist_tile.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/smart_playlist_builder_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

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
      child: BlocConsumer<PlaylistsCubit, PlaylistsState>(
        listener: (context, state) {
          if (state is PlaylistsLoaded) {
            _playlists = state.playlists;
          } else if (state is PlaylistUpdated) {
            _loadPlaylists();
          } else if (state is PlaylistsError) {
            AppSnackBar.show(
              context,
              AppLocalizations.of(context).tr(state.errorKey),
              isError: true,
            );
          }
        },
        builder: (context, state) {
          final list = state is PlaylistsLoaded ? state.playlists : _playlists;

          return CustomScrollView(
            controller: widget.scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xs,
                  AppSpacing.md,
                  AppSpacing.smMd,
                ),
                sliver: SliverToBoxAdapter(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final l10n = AppLocalizations.of(context);
                      final cards = [
                        QuickCollectionCard(
                          title: l10n.tr('favorites'),
                          subtitle: l10n.tr('favoritesSub'),
                          icon: Icons.favorite_rounded,
                          accent: const Color(0xFFEF4444),
                          onTap: () =>
                              Navigator.of(context)
                                  .pushNamed(AppRouter.favoritesRoute),
                        ),
                        QuickCollectionCard(
                          title: l10n.tr('recentlyPlayed'),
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
                              if (i > 0) const SizedBox(width: AppSpacing.smLg),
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
                              const SizedBox(width: AppSpacing.smLg),
                              Expanded(child: cards[1]),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.smLg),
                          Row(
                            children: [
                              Expanded(child: cards[2]),
                              const SizedBox(width: AppSpacing.smLg),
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
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                sliver: SliverToBoxAdapter(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xsSm,
                    children: [
                      Text(
                        AppLocalizations.of(context).tr('yourPlaylists'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font18,
                          fontWeight: FontWeight.w700,
                          color: colorScheme.onSurface,
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (list.isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PopupMenuButton<VoidCallback>(
                              tooltip: AppLocalizations.of(context)
                                  .tr('options'),
                              onSelected: (action) => action(),
                              itemBuilder: (context) => [
                                PopupMenuItem(
                                  value: _showImportM3uSheet,
                                  child: Text(
                                    AppLocalizations.of(context)
                                        .tr('importLabel'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: _showCreateSmartPlaylistSheet,
                                  child: Text(
                                    AppLocalizations.of(context)
                                        .tr('newSmartPlaylist'),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            FilledButton.tonalIcon(
                              onPressed: _showCreatePlaylistDialog,
                              icon: const Icon(
                                Icons.add_rounded,
                                size: AppSizing.size18,
                              ),
                              label: Text(
                                AppLocalizations.of(context).tr('newLabel'),
                              ),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.lg,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              if (state is PlaylistsLoading && _playlists.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: AppLoadingView(),
                )
              else if (list.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.lg,
                    ),
                    child: EmptyStateView(
                      icon: Icons.queue_music_rounded,
                      title: AppLocalizations.of(context).tr('noPlaylists'),
                      subtitle: AppLocalizations.of(context)
                          .tr('noPlaylistsSub'),
                      action: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        alignment: WrapAlignment.center,
                        children: [
                          FilledButton.icon(
                            onPressed: _showCreatePlaylistDialog,
                            icon: const Icon(
                              Icons.add_rounded,
                              size: AppSizing.size18,
                            ),
                            label: Text(
                              AppLocalizations.of(context).tr('newPlaylist'),
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _showCreateSmartPlaylistSheet,
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: AppSizing.size18,
                            ),
                            label: Text(
                              AppLocalizations.of(context)
                                  .tr('newSmartPlaylist'),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _showImportM3uSheet,
                            icon: const Icon(
                              Icons.file_open_outlined,
                              size: AppSizing.size18,
                            ),
                            label: Text(
                              AppLocalizations.of(context).tr('importLabel'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.sm,
                    0,
                    AppSpacing.xs,
                    AppSpacing.lg,
                  ),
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
                        onTogglePin: () => context
                            .read<PlaylistsCubit>()
                            .setPlaylistPinned(playlist.id, !playlist.isPinned),
                        onEditDetails: () => _showEditDetailsSheet(playlist),
                        onRename: () => _showRenamePlaylistDialog(playlist),
                        onDelete: () => _showDeleteConfirmationDialog(playlist),
                      );
                    },
                  ),
                ),
            ],
          );
        },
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

  Future<void> _showCreateSmartPlaylistSheet() async {
    final l10n = AppLocalizations.of(context);
    final res = await showAppBottomSheet<SmartPlaylistResult>(
      context: context,
      title: l10n.tr('newSmartPlaylist'),
      builder: (_) => const SmartPlaylistBuilderSheet(),
    );
    if (res == null || !mounted) return;
    final cubit = context.read<PlaylistsCubit>();
    await cubit.createSmartPlaylist(
      res.name,
      res.definition,
      description: res.description,
    );
    if (mounted && cubit.state is! PlaylistsError) {
      AppSnackBar.show(context, '${l10n.tr('created')} "${res.name}"');
    }
  }

  Future<void> _showEditDetailsSheet(Playlist playlist) async {
    final l10n = AppLocalizations.of(context);
    final result =
        await showAppBottomSheet<
          ({
            String name,
            String description,
            String? coverPath,
            bool clearCover,
          })
        >(
          context: context,
          title: l10n.tr('editDetails'),
          subtitle: l10n.playlistName(playlist.playlist),
          builder: (_) => _EditPlaylistDetailsBody(playlist: playlist),
        );
    if (result == null || !mounted) return;
    String? importedCover;
    if (!result.clearCover &&
        result.coverPath != null &&
        result.coverPath != playlist.coverPath) {
      importedCover = await context.read<PlaylistsCubit>().importCoverFile(
        result.coverPath!,
      );
    }
    if (!mounted) return;
    await context.read<PlaylistsCubit>().updatePlaylistMetadata(
      playlist.id,
      name: result.name,
      description: result.description,
      coverPath: importedCover,
      clearCover: result.clearCover,
    );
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
      initialValue: l10n.playlistName(playlist.playlist),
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
      message:
          '${l10n.tr('delete')} "${l10n.playlistName(playlist.playlist)}"?',
      confirmLabel: l10n.tr('delete'),
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;
    final cubit = context.read<PlaylistsCubit>();
    await cubit.deletePlaylist(playlist.id);
    if (mounted && cubit.state is! PlaylistsError) {
      AppSnackBar.show(
        context,
        '${l10n.tr('deleted')} "${l10n.playlistName(playlist.playlist)}"',
      );
    }
  }
}

class _EditPlaylistDetailsBody extends StatefulWidget {
  const _EditPlaylistDetailsBody({required this.playlist});

  final Playlist playlist;

  @override
  State<_EditPlaylistDetailsBody> createState() =>
      _EditPlaylistDetailsBodyState();
}

class _EditPlaylistDetailsBodyState extends State<_EditPlaylistDetailsBody> {
  late final TextEditingController _nameController;
  late final TextEditingController _descController;
  late final TextEditingController _coverController;
  bool _clearCover = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.playlist.playlist);
    _descController = TextEditingController(text: widget.playlist.description);
    _coverController = TextEditingController(
      text: widget.playlist.coverPath ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _coverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: l10n.tr('playlistName'),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _descController,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: l10n.tr('playlistDescriptionHint'),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _coverController,
          onChanged: (_) => setState(() => _clearCover = false),
          decoration: InputDecoration(
            labelText: l10n.tr('customCover'),
            hintText: '/storage/emulated/0/.../cover.jpg',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            suffixIcon: widget.playlist.coverPath != null
                ? IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: l10n.tr('removeCover'),
                    onPressed: () {
                      _coverController.clear();
                      setState(() => _clearCover = true);
                    },
                  )
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton(
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;
            Navigator.of(context).pop((
              name: name,
              description: _descController.text.trim(),
              coverPath: _coverController.text.trim().isEmpty
                  ? null
                  : _coverController.text.trim(),
              clearCover: _clearCover,
            ));
          },
          child: Text(l10n.tr('save')),
        ),
      ],
    );
  }
}
