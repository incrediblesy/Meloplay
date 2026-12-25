import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/app/widgets/player/player_bottom_app_bar.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/app/widgets/sheets/up_next_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

class QueuePage extends StatefulWidget {
  const QueuePage({super.key});

  @override
  State<QueuePage> createState() => _QueuePageState();
}

class _QueuePageState extends State<QueuePage> {
  static const int _filterThreshold = 15;

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _filterController = TextEditingController();
  bool _showFilter = false;
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final state = context.read<PlayerBloc>().state;
      if (state.currentIndex > 2 && state.playlist.isNotEmpty) {
        final offset = ((state.currentIndex - 1) * 70.0).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        );
        _scrollController.jumpTo(offset);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  void _toggleFilter() {
    setState(() {
      _showFilter = !_showFilter;
      if (!_showFilter) {
        _filterController.clear();
        _filterQuery = '';
      }
    });
  }

  Future<void> _showClearQueueDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: l10n.tr('clearQueue'),
      message: l10n.tr('clearQueueMsg'),
      confirmLabel: l10n.tr('clear'),
      isDestructive: true,
      icon: Icons.clear_all_rounded,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await context.read<PlayerBloc>().clearQueueConfirmed();
      if (!context.mounted) return;
      AppSnackBar.show(context, l10n.tr('queueCleared'));
    } catch (error, stack) {
      if (!context.mounted) return;
      AppSnackBar.show(context, l10n.tr('queueClearFailed'), isError: true);
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: 'QueueClear'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.playlist != curr.playlist ||
          prev.currentIndex != curr.currentIndex,
      builder: (context, state) {
        final playlist = state.playlist;
        final occurrences = <int, int>{};
        final keys = [
          for (final song in playlist)
            ValueKey(
              'queue_${song.id}_${occurrences.update(song.id, (count) => count + 1, ifAbsent: () => 0)}',
            ),
        ];

        final l10n = AppLocalizations.of(context);
        final listBottomPadding = EdgeInsets.only(
          bottom: PlayerBottomAppBar.reservedExtent(context) + AppSpacing.md,
        );
        final canFilter = playlist.length > _filterThreshold;
        final trimmedQuery = _filterQuery.trim().toLowerCase();
        final isFiltering = _showFilter && canFilter && trimmedQuery.isNotEmpty;
        final filteredEntries = isFiltering
            ? [
                for (var i = 0; i < playlist.length; i++)
                  if (playlist[i].title.toLowerCase().contains(trimmedQuery) ||
                      (playlist[i].artist ?? '').toLowerCase().contains(
                        trimmedQuery,
                      ))
                    (i, playlist[i]),
              ]
            : const <(int, SongModel)>[];

        return ThemedScaffold(
          title: l10n.tr('playQueue'),
          extendBody: true,
          bottomNavigationBar: const PlayerBottomAppBar(),
          actions: [
            if (canFilter)
              IconButton(
                icon: Icon(
                  _showFilter ? Icons.search_off_rounded : Icons.search_rounded,
                ),
                onPressed: _toggleFilter,
                tooltip: l10n.tr('filterSongs'),
              ),
            if (playlist.isNotEmpty) ...[
              IconButton(
                icon: const Icon(Icons.playlist_add_rounded),
                onPressed: () =>
                    showSaveQueueAsPlaylistDialog(context, playlist),
                tooltip: l10n.tr('saveAsPlaylist'),
              ),
              IconButton(
                icon: const Icon(Icons.clear_all_rounded),
                onPressed: () => _showClearQueueDialog(context),
                tooltip: l10n.tr('clearQueue'),
              ),
            ],
          ],
          body: playlist.isEmpty
              ? EmptyStateView(
                  icon: Icons.queue_music_rounded,
                  title: l10n.tr('queueEmpty'),
                  subtitle: l10n.tr('queueEmptySub'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.viewTop,
                        AppSpacing.md,
                        AppSpacing.sm,
                      ),
                      child: Text(
                        '${playlist.length} ${l10n.tr(playlist.length == 1 ? 'songSingular' : 'songPlural')} • ${l10n.tr('playingIndex')} #${state.currentIndex + 1}',
                        style: TextStyle(
                          fontSize: AppSizing.font13,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                    if (_showFilter && canFilter)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          AppSpacing.sm,
                        ),
                        child: TextField(
                          controller: _filterController,
                          onChanged: (v) => setState(() => _filterQuery = v),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: l10n.tr('filterSongs'),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: AppSizing.size19,
                            ),
                            suffixIcon: _filterQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: AppSizing.size18,
                                    ),
                                    tooltip: l10n.tr('clear'),
                                    onPressed: () {
                                      _filterController.clear();
                                      setState(() => _filterQuery = '');
                                    },
                                  )
                                : null,
                            filled: true,
                            fillColor: colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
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
                    Expanded(
                      child: isFiltering
                          ? (filteredEntries.isEmpty
                                ? EmptyStateView(
                                    icon: Icons.music_off_rounded,
                                    title: l10n.tr('noMatchingSongs'),
                                  )
                                : ListView.builder(
                                    padding: listBottomPadding,
                                    physics: const BouncingScrollPhysics(),
                                    itemCount: filteredEntries.length,
                                    itemBuilder: (context, idx) {
                                      final (origIndex, song) =
                                          filteredEntries[idx];
                                      return SongListTile(
                                        key: ValueKey(
                                          'queue_filtered_$origIndex',
                                        ),
                                        song: song,
                                        songs: playlist,
                                        onTapOverride: () {
                                          HapticFeedback.selectionClick();
                                          final bloc = context
                                              .read<PlayerBloc>();
                                          bloc.add(
                                            PlayerSeek(
                                              Duration.zero,
                                              index: origIndex,
                                            ),
                                          );
                                          if (!bloc.state.isPlaying) {
                                            bloc.add(PlayerPlay());
                                          }
                                        },
                                      );
                                    },
                                  ))
                          : ReorderableListView.builder(
                              scrollController: _scrollController,
                              padding: listBottomPadding,
                              physics: const BouncingScrollPhysics(),
                              onReorderItem: (oldIndex, newIndex) {
                                context.read<PlayerBloc>().add(
                                  PlayerMoveInQueue(
                                    oldIndex: oldIndex,
                                    newIndex: newIndex,
                                  ),
                                );
                              },
                              itemCount: playlist.length,
                              itemBuilder: (context, index) {
                                final song = playlist[index];
                                return Semantics(
                                  key: keys[index],
                                  customSemanticsActions: {
                                    if (index > 0)
                                      CustomSemanticsAction(
                                        label: l10n.tr('moveUp'),
                                      ): () => context.read<PlayerBloc>().add(
                                        PlayerMoveInQueue(
                                          oldIndex: index,
                                          newIndex: index - 1,
                                        ),
                                      ),
                                    if (index < playlist.length - 1)
                                      CustomSemanticsAction(
                                        label: l10n.tr('moveDown'),
                                      ): () => context.read<PlayerBloc>().add(
                                        PlayerMoveInQueue(
                                          oldIndex: index,
                                          newIndex: index + 1,
                                        ),
                                      ),
                                  },
                                  child: SongListTile(
                                    song: song,
                                    songs: playlist,
                                    isQueueMode: true,
                                    queueIndex: index,
                                    onTapOverride: () {
                                      HapticFeedback.selectionClick();
                                      final bloc = context.read<PlayerBloc>();
                                      bloc.add(
                                        PlayerSeek(Duration.zero, index: index),
                                      );
                                      if (!bloc.state.isPlaying) {
                                        bloc.add(PlayerPlay());
                                      }
                                    },
                                    removeFromQueue: () async {
                                      final bloc = context.read<PlayerBloc>();
                                      final currentPlaylist =
                                          bloc.state.playlist;
                                      var targetIndex = index;
                                      if (targetIndex < 0 ||
                                          targetIndex >=
                                              currentPlaylist.length ||
                                          currentPlaylist[targetIndex].id !=
                                              song.id) {
                                        final candidate = currentPlaylist
                                            .indexWhere((s) => s.id == song.id);
                                        if (candidate < 0) return;
                                        targetIndex = candidate;
                                      }
                                      final queueAfterRemoval =
                                          List<SongModel>.of(currentPlaylist)
                                            ..removeAt(targetIndex);
                                      try {
                                        await bloc.removeQueueOccurrence(
                                          targetIndex,
                                        );
                                        if (!context.mounted) return;
                                        AppSnackBar.show(
                                          context,
                                          l10n.tr('removedFromQueue'),
                                          actionLabel: l10n.tr('undo'),
                                          onAction: () async {
                                            try {
                                              await bloc.restoreQueueOccurrence(
                                                song: song,
                                                originalIndex: targetIndex,
                                                expectedQueue:
                                                    queueAfterRemoval,
                                              );
                                            } catch (error, stack) {
                                              if (context.mounted) {
                                                AppSnackBar.show(
                                                  context,
                                                  l10n.tr(
                                                    'undoQueueUnavailable',
                                                  ),
                                                  isError: true,
                                                );
                                              }
                                              unawaited(
                                                ErrorLogger.instance
                                                    .recordError(
                                                      error,
                                                      stack,
                                                      context: 'QueueUndo',
                                                    ),
                                              );
                                            }
                                          },
                                        );
                                      } catch (error, stack) {
                                        if (context.mounted) {
                                          AppSnackBar.show(
                                            context,
                                            l10n.tr('queueRemoveFailed'),
                                            isError: true,
                                          );
                                        }
                                        unawaited(
                                          ErrorLogger.instance.recordError(
                                            error,
                                            stack,
                                            context: 'QueueRemove',
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
