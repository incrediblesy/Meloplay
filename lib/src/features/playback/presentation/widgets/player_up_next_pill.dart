import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart' show LoopMode;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/presentation/sheets/up_next_sheet.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

/// Fixed-height, layout-stable Up Next row at the bottom of Now Playing.
/// Always reserves the same vertical slot so playback controls never shift
/// when Shuffle, Repeat, or queue position changes.
class PlayerUpNextPill extends StatelessWidget {
  const PlayerUpNextPill({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 36,
        child: Center(
          child: BlocBuilder<PlayerBloc, PlayerState>(
            buildWhen: (prev, curr) =>
                prev.currentIndex != curr.currentIndex ||
                prev.playlist.length != curr.playlist.length ||
                prev.playlist != curr.playlist ||
                prev.isShuffleEnabled != curr.isShuffleEnabled ||
                prev.loopMode != curr.loopMode,
            builder: (context, state) {
              if (state.playlist.isEmpty) {
                return const SizedBox.shrink();
              }

              String? nextTitle;
              IconData leadingIcon = Icons.queue_music_rounded;

              if (state.loopMode == LoopMode.one &&
                  state.currentIndex >= 0 &&
                  state.currentIndex < state.playlist.length) {
                nextTitle = state.playlist[state.currentIndex].title;
                leadingIcon = Icons.repeat_one_rounded;
              } else if (state.playlist.length > 1) {
                if (state.isShuffleEnabled) {
                  nextTitle = l10n.tr('shuffle');
                  leadingIcon = Icons.shuffle_rounded;
                } else {
                  final nextIndex = state.currentIndex + 1;
                  if (nextIndex >= 0 && nextIndex < state.playlist.length) {
                    nextTitle = state.playlist[nextIndex].title;
                  } else if (state.loopMode == LoopMode.all) {
                    nextTitle = state.playlist.first.title;
                    leadingIcon = Icons.repeat_rounded;
                  }
                }
              }

              return GestureDetector(
                onVerticalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) < -120) {
                    HapticFeedback.selectionClick();
                    showUpNextSheet(context);
                  }
                },
                child: Material(
                  color: ThemeColors.surfaceSubtle(context),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      showUpNextSheet(context);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            leadingIcon,
                            size: 15,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          if (nextTitle != null) ...[
                            Text(
                              '${l10n.tr('next')}: ',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ThemeColors.onSurfaceMuted(context),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                nextTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.88,
                                  ),
                                ),
                              ),
                            ),
                          ] else
                            Text(
                              l10n.tr('upNext'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ThemeColors.onSurfaceMuted(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
