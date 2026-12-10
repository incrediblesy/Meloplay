import 'dart:math' show max;
import 'dart:ui' show ImageFilter;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/app/navigation/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';

class HomeContinueListeningCard extends StatelessWidget {
  const HomeContinueListeningCard({
    super.key,
    required this.librarySongs,
    required this.onShuffleAll,
  });

  final List<SongModel> librarySongs;
  final ValueChanged<List<SongModel>> onShuffleAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.currentSong?.id != curr.currentSong?.id ||
          prev.isPlaying != curr.isPlaying,
      builder: (context, playerState) {
        final song = playerState.currentSong;
        if (song == null) {
          return Material(
            color: ThemeColors.surfaceSubtle(context),
            borderRadius: BorderRadius.circular(AppRadius.card),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                if (librarySongs.isNotEmpty) {
                  onShuffleAll(librarySongs);
                } else {
                  Navigator.of(context).pushNamed(AppRouter.scanRoute);
                }
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 88),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Icon(
                          librarySongs.isNotEmpty
                              ? Icons.play_circle_fill_rounded
                              : Icons.library_music_outlined,
                          color: colorScheme.primary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.smMd),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              librarySongs.isNotEmpty
                                  ? l10n.tr('shuffleAll')
                                  : l10n.tr('noSongsFound'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              librarySongs.isNotEmpty
                                  ? l10n.tr('continueListening')
                                  : l10n.tr('scanMusic'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: ThemeColors.onSurfaceMuted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: ThemeColors.onSurfaceMuted(context),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final baseSurface = ThemeColors.surfaceSubtle(context);
        final scrimBase = Theme.of(context).scaffoldBackgroundColor;
        final songId = int.tryParse(song.id) ?? 0;

        return ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Material(
            color: baseSurface,
            child: InkWell(
              onTap: () => showPlayerSheet(context),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Opacity(
                        opacity: isDark ? 0.42 : 0.24,
                        child: CachedArtwork(
                          id: songId,
                          type: ArtworkKind.audio,
                          size: 200,
                          decodeSize: 128,
                          borderRadius: 0,
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color.alphaBlend(
                              colorScheme.primary.withValues(
                                alpha: isDark ? 0.14 : 0.08,
                              ),
                              scrimBase.withValues(alpha: isDark ? 0.58 : 0.76),
                            ),
                            scrimBase.withValues(alpha: isDark ? 0.80 : 0.88),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.42 : 0.16,
                                ),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: CachedArtwork(
                            id: songId,
                            type: ArtworkKind.audio,
                            size: 74,
                            decodeSize: 256,
                            borderRadius: AppRadius.md,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.tr('continueListening'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                  color: colorScheme.primary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                song.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                song.artist ?? l10n.tr('unknownArtist'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: ThemeColors.onSurfaceMuted(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: () {
                            final bloc = context.read<PlayerBloc>();
                            bloc.add(
                              playerState.isPlaying
                                  ? PlayerPause()
                                  : PlayerPlay(),
                            );
                          },
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            minimumSize: const Size(46, 46),
                            padding: EdgeInsets.zero,
                          ),
                          child: Icon(
                            playerState.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 24,
                          ),
                        ),
                      ],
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

class HomeQuickActions extends StatelessWidget {
  const HomeQuickActions({
    super.key,
    required this.songs,
    required this.onShuffleAll,
  });

  final List<SongModel> songs;
  final VoidCallback onShuffleAll;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final actions = [
      (
        icon: Icons.shuffle_rounded,
        label: l10n.tr('shuffleAll'),
        color: Theme.of(context).colorScheme.primary,
        enabled: songs.isNotEmpty,
        onTap: () => onShuffleAll(),
      ),
      (
        icon: Icons.favorite_rounded,
        label: l10n.tr('favorites'),
        color: const Color(0xFFEC4899),
        enabled: true,
        onTap: () => Navigator.of(context).pushNamed(AppRouter.favoritesRoute),
      ),
      (
        icon: Icons.history_rounded,
        label: l10n.tr('recentlyPlayed'),
        color: const Color(0xFFF59E0B),
        enabled: true,
        onTap: () => Navigator.of(context).pushNamed(AppRouter.recentsRoute),
      ),
      (
        icon: Icons.trending_up_rounded,
        label: l10n.tr('mostPlayed'),
        color: const Color(0xFF10B981),
        enabled: true,
        onTap: () => Navigator.of(context).pushNamed(AppRouter.mostPlayedRoute),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        mainAxisExtent: max(56.0, MediaQuery.textScalerOf(context).scale(44)),
      ),
      itemCount: actions.length,
      itemBuilder: (context, index) {
        final item = actions[index];
        return Material(
          color: ThemeColors.surfaceSubtle(context),
          borderRadius: BorderRadius.circular(AppRadius.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: item.enabled ? item.onTap : null,
            child: Opacity(
              opacity: item.enabled ? 1.0 : 0.45,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Icon(item.icon, size: 20, color: item.color),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
