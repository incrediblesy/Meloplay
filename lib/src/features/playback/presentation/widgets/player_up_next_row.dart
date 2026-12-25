import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class PlayerUpNextRow extends StatelessWidget {
  const PlayerUpNextRow({super.key});

  static ({int? id, String? title, String labelKey}) preview(
    PlayerState state,
  ) {
    final queue = state.playlist;
    final index = state.currentIndex;
    if (queue.isEmpty) return (id: null, title: null, labelKey: 'queueEmpty');
    if (index < 0 ||
        index >= queue.length ||
        state.currentSong?.id != queue[index].id.toString()) {
      return (id: null, title: null, labelKey: 'playQueue');
    }
    if (state.loopMode == LoopMode.one) {
      final song = queue[index];
      return (id: song.id, title: song.title, labelKey: 'repeatOne');
    }
    if (state.isShuffleEnabled) {
      return (id: null, title: null, labelKey: 'shuffleEnabled');
    }
    final next = index + 1;
    if (next >= queue.length && state.loopMode != LoopMode.all) {
      return (id: null, title: null, labelKey: 'noUpcomingTrack');
    }
    final song = queue[next % queue.length];
    return (id: song.id, title: song.title, labelKey: 'upNext');
  }

  @override
  Widget build(BuildContext context) {
    final next = context
        .select<PlayerBloc, ({int? id, String? title, String labelKey})>(
          (bloc) => preview(bloc.state),
        );
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: l10n.tr('playQueue'),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () => Navigator.of(context).pushNamed(AppRouter.queueRoute),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                children: [
                  if (next.id case final id?) ...[
                    CachedArtwork(
                      id: id,
                      type: ArtworkKind.audio,
                      size: AppSizing.size36,
                      borderRadius: AppRadius.chip,
                    ),
                    const SizedBox(width: AppSpacing.smLg),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          l10n.tr(next.labelKey),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.primary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (next.title case final title?)
                          Text(
                            title,
                            style: theme.textTheme.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Icon(
                    Icons.queue_music_rounded,
                    size: AppSizing.size22,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
