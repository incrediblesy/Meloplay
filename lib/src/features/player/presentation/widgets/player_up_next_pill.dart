import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/sheets/up_next_sheet.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';

class PlayerUpNextPill extends StatelessWidget {
  const PlayerUpNextPill({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.currentIndex != curr.currentIndex ||
          prev.playlist.length != curr.playlist.length ||
          prev.playlist != curr.playlist ||
          prev.isShuffleEnabled != curr.isShuffleEnabled ||
          prev.loopMode != curr.loopMode,
      builder: (context, state) {
        if (state.playlist.length <= 1) {
          return const SizedBox.shrink();
        }

        final String? nextTitle;
        if (state.isShuffleEnabled) {
          nextTitle = l10n.tr('shuffle');
        } else {
          final nextIndex = state.currentIndex + 1;
          if (nextIndex >= 0 && nextIndex < state.playlist.length) {
            nextTitle = state.playlist[nextIndex].title;
          } else if (state.loopMode == LoopMode.all &&
              state.playlist.isNotEmpty) {
            nextTitle = state.playlist.first.title;
          } else {
            return const SizedBox.shrink();
          }
        }

        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticFeedback.selectionClick();
              showUpNextSheet(context);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    state.isShuffleEnabled
                        ? Icons.shuffle_rounded
                        : Icons.queue_music_rounded,
                    size: 14,
                    color: colorScheme.primary.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${l10n.tr('next')}: ',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      nextTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
