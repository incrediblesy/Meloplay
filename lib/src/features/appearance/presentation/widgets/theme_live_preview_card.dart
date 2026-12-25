import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';

class ThemeLivePreviewCard extends StatelessWidget {
  const ThemeLivePreviewCard({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final track = context
        .select<
          PlayerBloc?,
          ({String? id, String? title, String? artist, bool playing})
        >((bloc) {
          final state = bloc?.state;
          return (
            id: state?.currentSong?.id,
            title: state?.currentSong?.title,
            artist: state?.currentSong?.artist,
            playing: state?.isPlaying ?? false,
          );
        });
    final l10n = AppLocalizations.of(context);
    return Material(
      color: ThemeColors.miniPlayerSurface(context),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        height: AppSizing.size54,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Column(
            children: [
              SizedBox(
                height: AppSizing.size48,
                child: Row(
                  children: [
                    CachedArtwork(
                      id: int.tryParse(track.id ?? '') ?? 0,
                      type: ArtworkKind.audio,
                      size: AppSizing.size36,
                      borderRadius: AppRadius.sm,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.4,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title ?? l10n.tr('previewTrackTitle'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              l10n.mediaLabel(
                                track.artist,
                                fallback: l10n.tr('previewTrackArtist'),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: AppSizing.size32,
                      child: Icon(Icons.skip_previous_rounded),
                    ),
                    SizedBox(
                      width: AppSizing.size32,
                      child: Icon(
                        track.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(
                      width: AppSizing.size32,
                      child: Icon(Icons.skip_next_rounded),
                    ),
                  ],
                ),
              ),
              const Expanded(child: Center(child: _PreviewProgress())),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewProgress extends StatelessWidget {
  const _PreviewProgress();

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Builder(
        builder: (context) {
          final value = context.select<PlayerBloc?, double>((bloc) {
            final state = bloc?.state;
            final total = state?.duration.inMilliseconds ?? 0;
            return total > 0
                ? (state!.position.inMilliseconds / total).clamp(0.0, 1.0)
                : 0.62;
          });
          return LinearProgressIndicator(
            value: value,
            minHeight: 2,
            color: Theme.of(context).colorScheme.primary,
            backgroundColor: Theme.of(context).colorScheme.outlineVariant,
          );
        },
      ),
    );
  }
}
