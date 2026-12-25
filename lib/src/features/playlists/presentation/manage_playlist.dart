import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

import 'dart:async';

import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

class ManagePlaylist extends StatefulWidget {
  const ManagePlaylist({super.key, required this.playlist});

  final Playlist playlist;

  @override
  State<ManagePlaylist> createState() => _ManagePlaylistState();
}

class _ManagePlaylistState extends State<ManagePlaylist> {
  final Set<int> _selectedSongIds = {};
  final Set<int> _existingSongIds = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isLoading = true;
  bool _isSaving = false;
  bool _allowDiscardPop = false;

  @override
  void initState() {
    super.initState();
    _loadExistingSongs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges =>
      _selectedSongIds.length != _existingSongIds.length ||
      !_selectedSongIds.containsAll(_existingSongIds);

  Future<void> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final discard = await showAppConfirmDialog(
      context: context,
      title: l10n.tr('discardChanges'),
      message: l10n.tr('discardChangesMsg'),
      confirmLabel: l10n.tr('discard'),
      isDestructive: true,
      icon: Icons.warning_amber_rounded,
    );
    if (!discard || !mounted) return;
    setState(() => _allowDiscardPop = true);
    Navigator.of(context).pop();
  }

  Future<void> _loadExistingSongs() async {
    try {
      final cubit = context.read<PlaylistsCubit>();
      final songs = await cubit.queryPlaylistSongs(widget.playlist.id);
      if (!mounted) return;

      _existingSongIds
        ..clear()
        ..addAll(songs.map((s) => s.id));
      _selectedSongIds
        ..clear()
        ..addAll(_existingSongIds);
      setState(() => _isLoading = false);
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'ManagePlaylistLoad',
        ),
      );
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  List<SongModel> _filterSongs(List<SongModel> songs) {
    if (_searchQuery.isEmpty) return songs;
    final query = _searchQuery.toLowerCase();
    return songs.where((song) {
      return song.title.toLowerCase().contains(query) ||
          (song.artist ?? AppLocalizations.of(context).tr('unknown'))
              .toLowerCase()
              .contains(query);
    }).toList();
  }

  Future<void> _saveChanges(List<SongModel> allSongs) async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final cubit = context.read<PlaylistsCubit>();

    final toAdd = _selectedSongIds.difference(_existingSongIds);
    final toRemove = _existingSongIds.difference(_selectedSongIds);

    final byId = {for (final s in allSongs) s.id: s};
    var allSucceeded = true;
    try {
      for (final id in toAdd) {
        final song = byId[id];
        if (song != null) {
          final ok = await cubit.addToPlaylist(widget.playlist.id, song);
          if (!ok) allSucceeded = false;
        }
      }
      for (final id in toRemove) {
        final ok = await cubit.removeFromPlaylist(widget.playlist.id, id);
        if (!ok) allSucceeded = false;
      }
    } catch (_) {
      allSucceeded = false;
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }

    if (!mounted) return;
    if (!allSucceeded) {
      AppSnackBar.show(
        context,
        AppLocalizations.of(context).tr('error'),
        isError: true,
      );
      return;
    }
    AppSnackBar.show(
      context,
      '${AppLocalizations.of(context).tr('updated')} "${AppLocalizations.of(context).playlistName(widget.playlist.playlist)}"',
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<LibraryBloc, LibraryState>(
      builder: (context, homeState) {
        final allSongs = homeState.songs;
        final filteredSongs = _filterSongs(allSongs);

        return PopScope(
          canPop: _allowDiscardPop || (!_hasUnsavedChanges && !_isSaving),
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_isSaving) return;
            if (_hasUnsavedChanges) _confirmDiscard();
          },
          child: ThemedScaffold(
            title: AppLocalizations.of(context)
                .playlistName(widget.playlist.playlist),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: FilledButton(
                  onPressed: _isLoading || _isSaving || !_hasUnsavedChanges
                      ? null
                      : () => _saveChanges(allSongs),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                  ),
                  child: _isSaving
                      ? AppInlineSpinner(
                          size: AppSizing.size16,
                          color: colorScheme.onPrimary,
                        )
                      : Text(AppLocalizations.of(context).tr('save')),
                ),
              ),
            ],
            body: _isLoading
                ? const AppLoadingView()
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.viewTop,
                          AppSpacing.md,
                          AppSpacing.smLg,
                        ),
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) =>
                              setState(() => _searchQuery = value.trim()),
                          decoration: InputDecoration(
                            hintText: AppLocalizations.of(context)
                                .tr('filterSongs'),
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: AppSizing.size18,
                                    ),
                                    tooltip: AppLocalizations.of(context)
                                        .tr('clear'),
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: ThemeColors.inputFill(context),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppRadius.card,
                              ),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.smLg,
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.xsSm,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${_selectedSongIds.length} ${AppLocalizations.of(context).tr('selected')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppSizing.font13,
                                  fontWeight: FontWeight.w600,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.65,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  final allVisibleSelected = filteredSongs
                                      .every(
                                        (s) => _selectedSongIds.contains(s.id),
                                      );
                                  if (allVisibleSelected) {
                                    for (final s in filteredSongs) {
                                      _selectedSongIds.remove(s.id);
                                    }
                                  } else {
                                    for (final s in filteredSongs) {
                                      _selectedSongIds.add(s.id);
                                    }
                                  }
                                });
                              },
                              child: Text(
                                AppLocalizations.of(context).tr('toggleAll'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: filteredSongs.isEmpty
                            ? EmptyStateView(
                                icon: Icons.music_off_rounded,
                                title: AppLocalizations.of(context)
                                    .tr('noMatchingSongs'),
                              )
                            : ListView.builder(
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                physics: const BouncingScrollPhysics(),
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.lg,
                                ),
                                itemCount: filteredSongs.length,
                                itemBuilder: (context, index) {
                                  final song = filteredSongs[index];
                                  final selected = _selectedSongIds.contains(
                                    song.id,
                                  );
                                  return SongListTile(
                                    song: song,
                                    songs: filteredSongs,
                                    isSelectionMode: true,
                                    isSelected: selected,
                                    onSelectionChanged: (_) {
                                      setState(() {
                                        if (!_selectedSongIds.add(song.id)) {
                                          _selectedSongIds.remove(song.id);
                                        }
                                      });
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
