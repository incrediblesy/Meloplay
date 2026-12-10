import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

class ThemeLivePreviewCard extends StatelessWidget {
  const ThemeLivePreviewCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    PlayerState? playerState;
    try {
      playerState = context.watch<PlayerBloc>().state;
    } catch (_) {}

    final l10n = AppLocalizations.of(context);
    final currentSong = playerState?.currentSong;
    final songId = currentSong != null ? int.tryParse(currentSong.id) : null;
    final title = currentSong?.title ?? l10n.tr('previewTrackTitle');
    final artist = currentSong?.artist ?? l10n.tr('previewTrackArtist');
    final isPlaying = playerState?.isPlaying ?? false;
    final durationMs = playerState?.duration.inMilliseconds ?? 0;
    final positionMs = playerState?.position.inMilliseconds ?? 0;
    final progress = durationMs > 0
        ? (positionMs / durationMs).clamp(0.0, 1.0)
        : 0.62;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      padding: const EdgeInsets.all(AppSpacing.smMd),
      decoration: BoxDecoration(
        color: ThemeColors.miniPlayerSurface(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              if (songId != null)
                CachedArtwork(
                  id: songId,
                  type: ArtworkKind.audio,
                  size: AppSizing.miniPlayerArtwork,
                  decodeSize: 128,
                  borderRadius: 10,
                )
              else
                Container(
                  width: AppSizing.miniPlayerArtwork,
                  height: AppSizing.miniPlayerArtwork,
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.music_note_rounded,
                    color: colorScheme.primary,
                    size: AppSizing.iconMd,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppSizing.caption,
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary,
                ),
                child: Icon(
                  isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: AppSizing.iconMd,
                  color: colorScheme.onPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.xs),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: colorScheme.onSurface.withValues(alpha: 0.1),
              valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
            ),
          ),
        ],
      ),
    );
  }
}
