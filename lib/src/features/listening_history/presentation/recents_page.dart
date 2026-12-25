import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/app/widgets/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/listening_history/bloc/recents/recents_bloc.dart';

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
    AppSnackBar.show(context, l10n.tr('historyCleared'));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return BlocListener<PlayerBloc, PlayerState>(
      listenWhen: (prev, curr) => prev.currentSong?.id != curr.currentSong?.id,
      listener: (context, _) {
        context.read<RecentsBloc>().add(FetchRecents());
      },
      child: BlocBuilder<RecentsBloc, RecentsState>(
        builder: (context, state) {
          final songs = state is RecentsLoaded
              ? state.songs
              : const <SongModel>[];
          return SmartCollectionScaffold(
            title: l10n.tr('recentlyPlayed'),
            icon: Icons.history_rounded,
            accentColor: const Color(0xFFF59E0B),
            songs: songs,
            isLoading: state is RecentsLoading,
            errorMessage: state is RecentsError ? l10n.tr(state.message) : null,
            emptyTitle: l10n.tr('noListeningHistory'),
            emptySubtitle: l10n.tr('recentsSub'),
            actions: [
              if (songs.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.delete_sweep_rounded),
                  tooltip: l10n.tr('clearHistory'),
                  onPressed: _confirmClearHistory,
                ),
            ],
            onRefresh: () async {
              context.read<RecentsBloc>().add(FetchRecents());
            },
          );
        },
      ),
    );
  }
}
