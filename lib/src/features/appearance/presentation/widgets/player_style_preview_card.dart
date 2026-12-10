import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';

/// Pure, non-interactive vertical Now Playing phone-frame preview that visually
/// differentiates Classic, Immersive, Minimal, and Vinyl layouts alongside
/// the player's solid background and background intensity preferences.
class PlayerStylePreviewCard extends StatelessWidget {
  const PlayerStylePreviewCard({super.key, required this.state});

  final ThemeState state;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final glowAlpha = state.playerBackgroundSolid
        ? 0.0
        : (0.14 + state.playerBackgroundIntensity * 0.34).clamp(0.0, 0.50);

    final isImmersive = state.playerStyle == PlayerStyle.immersive;
    final isMinimal = state.playerStyle == PlayerStyle.minimal;
    final isVinyl = state.playerStyle == PlayerStyle.vinyl;

    final frameBg = (isMinimal && isDark)
        ? Colors.black
        : (state.playerBackgroundSolid
              ? scaffoldBg
              : Color.alphaBlend(
                  colorScheme.primary.withValues(alpha: glowAlpha),
                  scaffoldBg,
                ));

    return Semantics(
      label: l10n.tr('playerAppearance'),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Center(
          child: Container(
            width: 196,
            height: 276,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colorScheme.onSurface.withValues(alpha: 0.14),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22.5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: frameBg,
                  gradient: (state.playerBackgroundSolid || isMinimal)
                      ? null
                      : LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.alphaBlend(
                              colorScheme.primary.withValues(alpha: glowAlpha),
                              scaffoldBg,
                            ),
                            scaffoldBg,
                          ],
                        ),
                ),
                child: Stack(
                  children: [
                    // Full-bleed edge-to-edge artwork stage for Immersive
                    if (isImmersive) ...[
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: 176,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                colorScheme.primary.withValues(alpha: 0.72),
                                colorScheme.tertiary.withValues(alpha: 0.58),
                              ],
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              Icons.album_rounded,
                              size: 64,
                              color: colorScheme.onPrimary.withValues(
                                alpha: 0.85,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.68),
                                Colors.black.withValues(alpha: 0.28),
                                Colors.transparent,
                                scaffoldBg.withValues(alpha: 0.78),
                                scaffoldBg,
                              ],
                              stops: const [0.0, 0.16, 0.34, 0.64, 0.80],
                            ),
                          ),
                        ),
                      ),
                    ],
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      child: Column(
                        children: [
                          // Top bar handle
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                decoration: isImmersive
                                    ? BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.black.withValues(
                                          alpha: 0.32,
                                        ),
                                      )
                                    : null,
                                child: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 15,
                                  color: isImmersive
                                      ? Colors.white
                                      : ThemeColors.onSurfaceMuted(context),
                                ),
                              ),
                              Container(
                                width: 24,
                                height: 3,
                                decoration: BoxDecoration(
                                  color:
                                      (isImmersive
                                              ? Colors.white
                                              : colorScheme.onSurface)
                                          .withValues(
                                            alpha: isImmersive ? 0.55 : 0.25,
                                          ),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              Container(
                                width: 20,
                                height: 20,
                                decoration: isImmersive
                                    ? BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: Colors.black.withValues(
                                          alpha: 0.32,
                                        ),
                                      )
                                    : null,
                                child: Icon(
                                  Icons.auto_awesome_mosaic_outlined,
                                  size: 11,
                                  color: isImmersive
                                      ? Colors.white
                                      : ThemeColors.onSurfaceMuted(context),
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          if (isVinyl)
                            const _VinylPreviewArtwork()
                          else if (!isImmersive)
                            _SquarePreviewArtwork(isMinimal: isMinimal),
                          const Spacer(),
                          // Track title + artist + favorite
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.tr('previewTrackTitle'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onSurface,
                                      ),
                                    ),
                                    Text(
                                      l10n.tr('previewTrackArtist'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: ThemeColors.onSurfaceMuted(
                                          context,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.favorite_rounded,
                                size: 14,
                                color: colorScheme.primary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Seek bar
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: 0.42,
                              minHeight: 2.5,
                              backgroundColor: colorScheme.onSurface.withValues(
                                alpha: 0.16,
                              ),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                colorScheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          // Transport controls
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Icon(
                                Icons.shuffle_rounded,
                                size: 13,
                                color: ThemeColors.onSurfaceMuted(context),
                              ),
                              Icon(
                                Icons.skip_previous_rounded,
                                size: 18,
                                color: colorScheme.onSurface,
                              ),
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: colorScheme.primary,
                                ),
                                child: Icon(
                                  Icons.play_arrow_rounded,
                                  size: 18,
                                  color: colorScheme.onPrimary,
                                ),
                              ),
                              Icon(
                                Icons.skip_next_rounded,
                                size: 18,
                                color: colorScheme.onSurface,
                              ),
                              Icon(
                                Icons.repeat_rounded,
                                size: 13,
                                color: ThemeColors.onSurfaceMuted(context),
                              ),
                            ],
                          ),
                          if (!isMinimal) ...[
                            const SizedBox(height: 8),
                            // Subtle utility dock pill
                            Container(
                              height: 18,
                              decoration: BoxDecoration(
                                color: ThemeColors.surfaceSubtle(context),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: [
                                  Icon(
                                    Icons.lyrics_outlined,
                                    size: 10,
                                    color: ThemeColors.onSurfaceMuted(context),
                                  ),
                                  Icon(
                                    Icons.speed_rounded,
                                    size: 10,
                                    color: ThemeColors.onSurfaceMuted(context),
                                  ),
                                  Icon(
                                    Icons.equalizer_rounded,
                                    size: 10,
                                    color: colorScheme.primary,
                                  ),
                                  Icon(
                                    Icons.bedtime_outlined,
                                    size: 10,
                                    color: ThemeColors.onSurfaceMuted(context),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VinylPreviewArtwork extends StatelessWidget {
  const _VinylPreviewArtwork();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final scaffoldBg = theme.scaffoldBackgroundColor;
    return SizedBox(
      width: 108,
      height: 108,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: 108,
            height: 108,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                colors: [
                  Color(0xFF202026),
                  Color(0xFF121216),
                  Color(0xFF1A1A20),
                  Color(0xFF0C0C10),
                ],
                stops: [0.0, 0.50, 0.78, 1.0],
              ),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 1.2,
              ),
            ),
            child: Center(
              child: Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      colorScheme.primary.withValues(alpha: 0.75),
                      colorScheme.tertiary.withValues(alpha: 0.55),
                    ],
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.22),
                    width: 1,
                  ),
                ),
                child: Center(
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scaffoldBg,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Miniature tonearm
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorScheme.primary,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.5),
                  width: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SquarePreviewArtwork extends StatelessWidget {
  const _SquarePreviewArtwork({required this.isMinimal});

  final bool isMinimal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      width: isMinimal ? 82 : 108,
      height: isMinimal ? 82 : 108,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colorScheme.primary.withValues(alpha: isMinimal ? 0.28 : 0.65),
            colorScheme.tertiary.withValues(alpha: isMinimal ? 0.16 : 0.45),
          ],
        ),
        borderRadius: BorderRadius.circular(isMinimal ? 12 : 16),
        border: isMinimal
            ? Border.all(
                color: colorScheme.onSurface.withValues(
                  alpha: isDark ? 0.18 : 0.12,
                ),
                width: 1,
              )
            : null,
      ),
      child: Icon(
        Icons.music_note_rounded,
        size: isMinimal ? 30 : 42,
        color: colorScheme.onPrimary.withValues(alpha: 0.9),
      ),
    );
  }
}
