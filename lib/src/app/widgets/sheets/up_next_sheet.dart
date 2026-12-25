import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/shared/presentation/player/animated_eq_bars.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Prompts the user for a playlist name and saves [songs] as a new playlist.
Future<void> showSaveQueueAsPlaylistDialog(
  BuildContext context,
  List<SongModel> songs,
) async {
  if (songs.isEmpty) return;
  final l10n = AppLocalizations.of(context);
  final name = await showAppTextInputDialog(
    context: context,
    title: l10n.tr('saveAsPlaylist'),
    hintText: l10n.tr('playlistName'),
    confirmLabel: l10n.tr('save'),
    cancelLabel: l10n.tr('cancel'),
  );
  if (name == null || name.isEmpty || !context.mounted) return;
  final createdId = await context
      .read<PlaylistsCubit>()
      .createPlaylistWithSongs(name, songs);
  if (!context.mounted || createdId == null) return;
  AppSnackBar.show(context, '${l10n.tr('savedPlaylist')} "$name"');
}

/// Opens an in-place "Up Next" queue bottom sheet from Now Playing.
Future<void> showUpNextSheet(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('upNext'),
    trailing: BlocSelector<PlayerBloc, PlayerState, int>(
      selector: (state) => state.playlist.length,
      builder: (sheetCtx, queueLen) {
        if (queueLen == 0) return const SizedBox.shrink();
        final sheetL10n = AppLocalizations.of(sheetCtx);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '$queueLen ${sheetL10n.tr(queueLen == 1 ? 'songSingular' : 'songPlural')}',
              style: TextStyle(
                fontSize: AppSizing.font12,
                fontWeight: FontWeight.w600,
                color: Theme.of(sheetCtx).colorScheme.onSurface
                    .withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            IconButton(
              icon: const Icon(
                Icons.open_in_full_rounded,
                size: AppSizing.size20,
              ),
              tooltip: sheetL10n.tr('playQueue'),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                final rootNav = Navigator.of(context);
                Navigator.of(sheetCtx).pop();
                rootNav.pushNamed(AppRouter.queueRoute);
              },
            ),
            IconButton(
              icon: const Icon(
                Icons.playlist_add_rounded,
                size: AppSizing.size22,
              ),
              tooltip: sheetL10n.tr('saveAsPlaylist'),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                final currentQueue = sheetCtx.read<PlayerBloc>().state.playlist;
                showSaveQueueAsPlaylistDialog(sheetCtx, currentQueue);
              },
            ),
            TextButton(
              onPressed: () async {
                final confirmed = await showAppConfirmDialog(
                  context: sheetCtx,
                  title: sheetL10n.tr('clearQueue'),
                  message: sheetL10n.tr('clearQueueMsg'),
                  confirmLabel: sheetL10n.tr('clear'),
                  isDestructive: true,
                );
                if (!confirmed || !sheetCtx.mounted) return;
                final rootContext = Navigator.of(
                  sheetCtx,
                  rootNavigator: true,
                ).context;
                try {
                  await sheetCtx.read<PlayerBloc>().clearQueueConfirmed();
                  if (!sheetCtx.mounted) return;
                  Navigator.of(sheetCtx).pop();
                  if (rootContext.mounted) {
                    AppSnackBar.show(rootContext, sheetL10n.tr('queueCleared'));
                  }
                } catch (error, stack) {
                  if (sheetCtx.mounted) {
                    AppSnackBar.show(
                      sheetCtx,
                      sheetL10n.tr('queueClearFailed'),
                      isError: true,
                    );
                  }
                  unawaited(
                    ErrorLogger.instance.recordError(
                      error,
                      stack,
                      context: 'UpNextQueueClear',
                    ),
                  );
                }
              },
              child: Text(sheetL10n.tr('clear')),
            ),
          ],
        );
      },
    ),
    contentPadding: const EdgeInsets.fromLTRB(
      AppSpacing.sm,
      0,
      AppSpacing.sm,
      AppSpacing.smMd,
    ),
    scrollContent: false,
    builder: (_) => const _UpNextBody(),
  );
}

class _UpNextBody extends StatefulWidget {
  const _UpNextBody();

  @override
  State<_UpNextBody> createState() => _UpNextBodyState();
}

class _UpNextBodyState extends State<_UpNextBody> {
  static const double _itemHeight = 72.0;
  final ScrollController _scrollController = ScrollController();
  bool _didInitialScroll = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToCurrent() {
    if (_didInitialScroll || !mounted || !_scrollController.hasClients) return;
    _didInitialScroll = true;
    final currentIndex = context.read<PlayerBloc>().state.currentIndex;
    if (currentIndex <= 0) return;
    final viewport = _scrollController.position.viewportDimension;
    final target = (currentIndex * _itemHeight - (viewport * 0.25)).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.jumpTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final availableHeight =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewInsetsOf(context).bottom;
    final maxSheetHeight = (availableHeight * 0.58).clamp(140.0, 520.0);
    final scaledRowHeight = MediaQuery.textScalerOf(context)
        .scale(_itemHeight)
        .clamp(_itemHeight, 108.0);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxSheetHeight),
      child: BlocBuilder<PlayerBloc, PlayerState>(
        buildWhen: (prev, curr) =>
            prev.playlist != curr.playlist ||
            prev.currentIndex != curr.currentIndex ||
            prev.isPlaying != curr.isPlaying,
        builder: (context, state) {
          final playlist = state.playlist;
          if (playlist.isEmpty) {
            return EmptyStateView(
              icon: Icons.queue_music_rounded,
              title: AppLocalizations.of(context).tr('queueEmpty'),
            );
          }

          final occurrences = <int, int>{};
          final keys = [
            for (final song in playlist)
              ValueKey(
                'upnext_${song.id}_${occurrences.update(song.id, (count) => count + 1, ifAbsent: () => 0)}',
              ),
          ];
          return ReorderableListView.builder(
            scrollController: _scrollController,
            itemCount: playlist.length,
            onReorderItem: (oldIndex, newIndex) {
              context.read<PlayerBloc>().add(
                PlayerMoveInQueue(oldIndex: oldIndex, newIndex: newIndex),
              );
            },
            itemBuilder: (context, index) {
              final song = playlist[index];
              final isCurrent = index == state.currentIndex;
              final itemL10n = AppLocalizations.of(context);
              return Semantics(
                key: keys[index],
                customSemanticsActions: {
                  if (index > 0)
                    CustomSemanticsAction(label: itemL10n.tr('moveUp')): () =>
                        context.read<PlayerBloc>().add(
                          PlayerMoveInQueue(
                            oldIndex: index,
                            newIndex: index - 1,
                          ),
                        ),
                  if (index < playlist.length - 1)
                    CustomSemanticsAction(label: itemL10n.tr('moveDown')): () =>
                        context.read<PlayerBloc>().add(
                          PlayerMoveInQueue(
                            oldIndex: index,
                            newIndex: index + 1,
                          ),
                        ),
                },
                child: SizedBox(
                  height: scaledRowHeight,
                  child: Material(
                    color: isCurrent
                        ? colorScheme.primary.withValues(alpha: 0.14)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.smLg,
                        vertical: AppSpacing.xxs,
                      ),
                      leading: Stack(
                        alignment: Alignment.center,
                        children: [
                          CachedArtwork(
                            id: song.albumId ?? 0,
                            type: ArtworkKind.album,
                            fallbackAudioId: song.id,
                            size: AppSizing.size44,
                            decodeSize: 256,
                            borderRadius: AppRadius.artwork,
                          ),
                          if (isCurrent)
                            Container(
                              width: AppSizing.size44,
                              height: AppSizing.size44,
                              decoration: BoxDecoration(
                                color: AppArtworkColors.scrim(0.5),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.artwork,
                                ),
                              ),
                              child: Center(
                                child: AnimatedEqBars(
                                  isPlaying: state.isPlaying,
                                  color: colorScheme.primary,
                                  size: AppSizing.size18,
                                ),
                              ),
                            ),
                        ],
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font14,
                          fontWeight: isCurrent
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isCurrent
                              ? colorScheme.primary
                              : colorScheme.onSurface,
                        ),
                      ),
                      subtitle: Text(
                        AppLocalizations.of(context).mediaLabel(
                          song.artist,
                          fallback: AppLocalizations.of(context)
                              .tr('unknownArtist'),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font12,
                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              size: AppSizing.size18,
                            ),
                            tooltip: AppLocalizations.of(context).tr('remove'),
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: () async {
                              final bloc = context.read<PlayerBloc>();
                              final queueAfterRemoval = List<SongModel>.of(
                                state.playlist,
                              )..removeAt(index);
                              final oldIndex = index;
                              try {
                                await bloc.removeQueueOccurrence(index);
                                if (!context.mounted) return;
                                AppSnackBar.show(
                                  context,
                                  itemL10n.tr('removedFromQueue'),
                                  actionLabel: itemL10n.tr('undo'),
                                  onAction: () async {
                                    try {
                                      await bloc.restoreQueueOccurrence(
                                        song: song,
                                        originalIndex: oldIndex,
                                        expectedQueue: queueAfterRemoval,
                                      );
                                    } catch (error, stack) {
                                      if (context.mounted) {
                                        AppSnackBar.show(
                                          context,
                                          itemL10n.tr('undoQueueUnavailable'),
                                          isError: true,
                                        );
                                      }
                                      unawaited(
                                        ErrorLogger.instance.recordError(
                                          error,
                                          stack,
                                          context: 'UpNextQueueUndo',
                                        ),
                                      );
                                    }
                                  },
                                );
                              } catch (error, stack) {
                                if (context.mounted) {
                                  AppSnackBar.show(
                                    context,
                                    itemL10n.tr('queueRemoveFailed'),
                                    isError: true,
                                  );
                                }
                                unawaited(
                                  ErrorLogger.instance.recordError(
                                    error,
                                    stack,
                                    context: 'UpNextQueueRemove',
                                  ),
                                );
                              }
                            },
                          ),
                          ReorderableDragStartListener(
                            index: index,
                            child: Semantics(
                              label: AppLocalizations.of(context).tr('reorder'),
                              button: true,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 48,
                                  minHeight: 48,
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.drag_handle_rounded,
                                    color: colorScheme.onSurface.withValues(
                                      alpha: 0.45,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        context.read<PlayerBloc>().add(
                          PlayerSeek(Duration.zero, index: index),
                        );
                        if (!state.isPlaying) {
                          context.read<PlayerBloc>().add(PlayerPlay());
                        }
                      },
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
