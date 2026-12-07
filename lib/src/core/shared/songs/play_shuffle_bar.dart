import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

/// Reusable Material 3 Shuffle + Play All action bar for song collections.
class PlayShuffleBar extends StatelessWidget {
  const PlayShuffleBar({
    super.key,
    required this.songs,
    this.playLabel,
  });

  final List<SongModel> songs;
  final String? playLabel;

  @override
  Widget build(BuildContext context) {
    if (songs.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);

    return Row(
      children: [
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () {
              final idx = DateTime.now().millisecondsSinceEpoch % songs.length;
              context.read<PlayerBloc>().add(const PlayerSetShuffle(true));
              context.read<PlayerBloc>().add(
                PlayerLoadPlaylist(
                  mediaItem: songs[idx].toMediaItem(),
                  playlist: songs,
                ),
              );
            },
            icon: const Icon(Icons.shuffle_rounded, size: 18),
            label: Text(
              l10n.tr('shuffle'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FilledButton.icon(
            onPressed: () {
              context.read<PlayerBloc>().add(const PlayerSetShuffle(false));
              context.read<PlayerBloc>().add(
                PlayerLoadPlaylist(
                  mediaItem: songs.first.toMediaItem(),
                  playlist: songs,
                ),
              );
            },
            icon: const Icon(Icons.play_arrow_rounded, size: 19),
            label: Text(
              playLabel ?? l10n.tr('playAll'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(36),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
