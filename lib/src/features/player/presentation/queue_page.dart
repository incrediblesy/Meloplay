import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/app_dialog.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/shared/up_next_sheet.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class QueuePage extends StatefulWidget {
  const QueuePage({super.key});

  @override
  State<QueuePage> createState() => _QueuePageState();
}

class _QueuePageState extends State<QueuePage> {
  final ScrollController _scrollController = ScrollController();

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
    super.dispose();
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
    context.read<PlayerBloc>().add(const PlayerClearQueue());
    AppSnackBar.show(context, l10n.tr('queueCleared'));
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

        final l10n = AppLocalizations.of(context);
        return ThemedScaffold(
          title: l10n.tr('playQueue'),
          extendBody: true,
          bottomNavigationBar: const PlayerBottomAppBar(),
          actions: [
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
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(
                        '${playlist.length} ${l10n.tr(playlist.length == 1 ? 'songSingular' : 'songPlural')} • ${l10n.tr('playingIndex')} #${state.currentIndex + 1}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ReorderableListView.builder(
                        scrollController: _scrollController,
                        padding: const EdgeInsets.only(bottom: 100),
                        physics: const BouncingScrollPhysics(),
                        onReorderItem: (oldIndex, newIndex) {
                          if (newIndex > oldIndex) newIndex--;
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
                          return SongListTile(
                            key: ValueKey('queue_${song.id}'),
                            song: song,
                            songs: playlist,
                            isQueueMode: true,
                            removeFromQueue: () {
                              context.read<PlayerBloc>().add(
                                PlayerRemoveFromQueue(index),
                              );
                              AppSnackBar.show(
                    context,
                    AppLocalizations.of(context).tr('removedFromQueue'),
                  );
                            },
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
