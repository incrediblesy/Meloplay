import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/features/playlists/data/m3u_helper.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';
import 'package:meloplay/src/shared/media/presentation/collections/media_collection_header.dart';
import 'package:meloplay/src/app/widgets/songs/play_shuffle_bar.dart';
import 'package:meloplay/src/app/widgets/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/features/library/data/song_catalog.dart';
import 'package:meloplay/src/shared/media/presentation/playlist_cover.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/smart_playlist_builder_sheet.dart';
import 'package:share_plus/share_plus.dart';

class PlaylistDetailsPage extends StatefulWidget {
  const PlaylistDetailsPage({super.key, required this.playlist});

  final Playlist playlist;

  @override
  State<PlaylistDetailsPage> createState() => _PlaylistDetailsPageState();
}

class _PlaylistDetailsPageState extends State<PlaylistDetailsPage> {
  List<SongModel> _songs = [];
  late String _playlistName;
  late String _description;
  SmartPlaylistDefinition? _smartDef;
  Color? _ambientColor;
  int? _lastColorSongId;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _playlistName = widget.playlist.playlist;
    _description = widget.playlist.description;
    _smartDef = widget.playlist.smartDefinition;
    if (!widget.playlist.isSmart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<PlaylistsCubit>().queryPlaylistSongs(widget.playlist.id);
        }
      });
    }
  }

  List<SongModel> _evaluateSmartSongs(BuildContext context) {
    final def = _smartDef;
    if (def == null) return const [];
    final allSongs = context.watch<LibraryBloc>().state.songs;
    final repo = AppScope.maybe<SongCatalog>(context);
    final favs = repo?.favoriteIdsSnapshot() ?? const <String>{};
    final counts = repo?.playCountsSnapshot() ?? const <String, int>{};
    return SmartPlaylistEvaluator.evaluate(
      def,
      allSongs,
      favoriteIds: favs,
      playCounts: counts,
    );
  }

  Future<void> _editSmartRules() async {
    final l10n = AppLocalizations.of(context);
    final res = await showAppBottomSheet<SmartPlaylistResult>(
      context: context,
      title: l10n.tr('newSmartPlaylist'),
      builder: (_) => SmartPlaylistBuilderSheet(
        initialName: _playlistName,
        initialDescription: _description,
        initialDefinition: _smartDef,
      ),
    );
    if (res == null || !mounted) return;
    final ok = await context.read<PlaylistsCubit>().updateSmartPlaylist(
      widget.playlist.id,
      name: res.name,
      description: res.description,
      definition: res.definition,
    );
    if (ok && mounted) {
      setState(() {
        _playlistName = res.name;
        _description = res.description;
        _smartDef = res.definition;
      });
    }
  }

  void _resolveAmbientColor(List<SongModel> songs) {
    if (songs.isEmpty) return;
    final firstId = songs.first.id;
    if (_lastColorSongId == firstId) return;
    _lastColorSongId = firstId;

    final cached = ArtworkColorExtractor.peek(firstId);
    if (cached != null) {
      _ambientColor = cached;
      return;
    }
    unawaited(
      ArtworkColorExtractor.extractForSong(firstId).then((color) {
        if (!mounted || _lastColorSongId != firstId || color == null) return;
        setState(() => _ambientColor = color);
      }),
    );
  }

  Future<void> _openManageSongs() async {
    await Navigator.of(context).pushNamed(
      AppRouter.managePlaylistRoute,
      arguments: ManagePlaylistArgs(
        playlist: Playlist(
          id: widget.playlist.id,
          playlist: _playlistName,
          numOfSongs: _songs.length,
        ),
      ),
    );
    if (mounted) {
      await context.read<PlaylistsCubit>().queryPlaylistSongs(
        widget.playlist.id,
      );
    }
  }

  Future<void> _showRenameDialog() async {
    final l10n = AppLocalizations.of(context);
    final previousName = _playlistName;
    final name = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('renamePlaylist'),
      hintText: l10n.tr('playlistName'),
      initialValue: _playlistName,
      confirmLabel: l10n.tr('save'),
    );
    if (name == null || !mounted) return;
    setState(() => _playlistName = name);
    final ok = await context.read<PlaylistsCubit>().renamePlaylist(
      widget.playlist.id,
      name,
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _playlistName = previousName);
      return;
    }
    AppSnackBar.show(
      context,
      '${AppLocalizations.of(context).tr('renamedTo')} "$name"',
    );
  }

  Future<void> _removeSong(SongModel song) async {
    final cubit = context.read<PlaylistsCubit>();
    final ok = await cubit.removeFromPlaylist(widget.playlist.id, song.id);
    if (!mounted || !ok) return;
    await cubit.queryPlaylistSongs(widget.playlist.id);
    if (mounted) {
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('removed')} "${song.title}"',
      );
    }
  }

  Future<bool> _removeSelectedSongs(List<SongModel> selected) async {
    final cubit = context.read<PlaylistsCubit>();
    var removedCount = 0;
    for (final song in selected) {
      final ok = await cubit.removeFromPlaylist(widget.playlist.id, song.id);
      if (ok) removedCount++;
    }
    if (!mounted) return false;
    if (removedCount > 0) {
      await cubit.queryPlaylistSongs(widget.playlist.id);
      if (mounted) {
        AppSnackBar.show(
          context,
          '${AppLocalizations.of(context).tr('removed')} ($removedCount)',
        );
      }
      return true;
    }
    AppSnackBar.show(
      context,
      AppLocalizations.of(context).tr('couldNotRemoveSongs'),
      isError: true,
    );
    return false;
  }

  Future<void> _exportPlaylist() async {
    if (_isExporting) return;
    _isExporting = true;
    try {
      final songs = widget.playlist.isSmart
          ? _evaluateSmartSongs(context)
          : _songs;
      final l10n = AppLocalizations.of(context);
      final file = await M3uHelper.writeTempM3u(
        _playlistName,
        songs,
        unknownArtist: l10n.tr('unknownArtist'),
      );
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: '$_playlistName.m3u'),
      );
    } catch (error, stack) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('couldNotExportPlaylist'),
          isError: true,
        );
      }
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'ExportPlaylist',
        ),
      );
    } finally {
      _isExporting = false;
    }
  }

  Widget _buildCoverMosaic(List<SongModel> songs, ColorScheme colorScheme) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const size = 168.0;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.artworkLarge),
        boxShadow: [
          BoxShadow(
            color: (_ambientColor ?? AppArtworkColors.background).withValues(
              alpha: isDark ? 0.30 : 0.12,
            ),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: PlaylistCoverWidget(
        coverPath: widget.playlist.coverPath,
        songs: songs,
        isSmart: widget.playlist.isSmart,
        size: size,
        borderRadius: AppRadius.artworkLarge,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return BlocConsumer<PlaylistsCubit, PlaylistsState>(
      listener: (context, state) {
        if (state is PlaylistsSongsLoaded &&
            (state.playlistId == null ||
                state.playlistId == widget.playlist.id)) {
          _songs = state.songs;
          _resolveAmbientColor(state.songs);
        } else if (state is PlaylistsError) {
          AppSnackBar.show(context, l10n.tr(state.errorKey), isError: true);
        }
      },
      builder: (context, state) {
        final isMatchingSongs =
            state is PlaylistsSongsLoaded &&
            (state.playlistId == null ||
                state.playlistId == widget.playlist.id);
        final songs = widget.playlist.isSmart
            ? _evaluateSmartSongs(context)
            : (isMatchingSongs ? state.songs : _songs);
        if (songs.isNotEmpty) {
          _resolveAmbientColor(songs);
        }
        final runtime = formatTotalRuntime(songs, l10n);
        final subtitleParts = <String>[
          '${songs.length} ${l10n.tr(songs.length == 1 ? 'songSingular' : 'songPlural')}',
          if (runtime.isNotEmpty) runtime,
        ];

        return SmartCollectionScaffold(
          title: AppLocalizations.of(context).playlistName(_playlistName),
          icon: widget.playlist.isSmart
              ? Icons.auto_awesome_rounded
              : Icons.playlist_play_rounded,
          accentColor: _ambientColor,
          songs: songs,
          isLoading:
              !widget.playlist.isSmart &&
              state is PlaylistsLoading &&
              songs.isEmpty,
          emptyTitle: l10n.tr('playlistEmpty'),
          emptySubtitle: l10n.tr('playlistEmptySub'),
          emptyAction: widget.playlist.isSmart
              ? FilledButton.icon(
                  onPressed: _editSmartRules,
                  icon: const Icon(Icons.auto_awesome_rounded),
                  label: Text(l10n.tr('editDetails')),
                )
              : FilledButton.icon(
                  onPressed: _openManageSongs,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.tr('addSongs')),
                ),
          collapseOffset: 175,
          actions: [
            if (songs.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: _exportPlaylist,
                tooltip: l10n.tr('exportM3u'),
              ),
            if (widget.playlist.isSmart)
              IconButton(
                icon: const Icon(Icons.auto_awesome_rounded),
                onPressed: _editSmartRules,
                tooltip: l10n.tr('editDetails'),
              )
            else ...[
              IconButton(
                icon: const Icon(Icons.playlist_add_rounded),
                onPressed: _openManageSongs,
                tooltip: l10n.tr('addSongs'),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined),
                onPressed: _showRenameDialog,
                tooltip: l10n.tr('renamePlaylist'),
              ),
            ],
          ],
          onRefresh: widget.playlist.isSmart
              ? null
              : () => context.read<PlaylistsCubit>().queryPlaylistSongs(
                  widget.playlist.id,
                ),
          onBulkRemoveFromPlaylist: widget.playlist.isSmart
              ? null
              : _removeSelectedSongs,
          customHeader: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lgSm,
              AppSpacing.xs,
              AppSpacing.lgSm,
              AppSpacing.mdSm,
            ),
            child: Column(
              children: [
                _buildCoverMosaic(songs, colorScheme),
                const SizedBox(height: AppSpacing.mdSm),
                MarqueeText(
                  AppLocalizations.of(context).playlistName(_playlistName),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppSizing.font20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.tiny),
                Text(
                  subtitleParts.join(' • '),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppSizing.font13,
                    color: colorScheme.onSurface.withValues(alpha: 0.64),
                  ),
                ),
                const SizedBox(height: AppSpacing.mdSm),
                PlayShuffleBar(songs: songs, playLabel: l10n.tr('play')),
              ],
            ),
          ),
          itemBuilder: (context, song, _) => SongListTile(
            song: song,
            songs: songs,
            onRemoveFromPlaylist: widget.playlist.isSmart
                ? null
                : () => _removeSong(song),
          ),
        );
      },
    );
  }
}
