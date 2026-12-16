import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';

class PlayerStylePreviewCard extends StatelessWidget {
  const PlayerStylePreviewCard({super.key, required this.state});

  final ThemeState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final style = state.playerStyle;
    final fullBleed = style == PlayerStyle.immersive;
    final tintedImmersive =
        fullBleed &&
        !state.playerBackgroundSolid &&
        !ThemeColors.isAmoled(context);
    final tint = state.playerBackgroundSolid || ThemeColors.isAmoled(context)
        ? 0.0
        : switch (style) {
                PlayerStyle.minimal => 0.0,
                PlayerStyle.immersive => 0.34,
                _ => 0.18,
              } *
              state.playerBackgroundIntensity;
    final artworkSize = switch (style) {
      PlayerStyle.immersive => 118.0,
      PlayerStyle.minimal => 84.0,
      _ => 104.0,
    };
    final surface = tintedImmersive
        ? Color.alphaBlend(
            colors.primary.withValues(
              alpha: (state.playerBackgroundIntensity * 0.30).clamp(0.0, 0.45),
            ),
            const Color(0xFF101014),
          )
        : theme.scaffoldBackgroundColor;
    return Semantics(
      label: l10n.tr('playerAppearance'),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Center(
          child: Container(
            width: 196,
            height: 282,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: surface,
              gradient: !fullBleed && tint > 0
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color.alphaBlend(
                          colors.primary.withValues(alpha: tint),
                          theme.scaffoldBackgroundColor,
                        ),
                        theme.scaffoldBackgroundColor,
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              children: [
                if (!fullBleed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                    child: _PreviewHeader(label: l10n.tr('nowPlaying')),
                  ),
                if (fullBleed)
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.alphaBlend(Colors.black54, colors.primary),
                            colors.tertiary,
                            surface,
                          ],
                          stops: const [0, 0.55, 1],
                        ),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const Center(
                            child: Icon(
                              Icons.album_rounded,
                              size: 44,
                              color: Colors.white70,
                            ),
                          ),
                          Positioned(
                            top: 12,
                            left: 12,
                            right: 12,
                            child: _PreviewHeader(
                              label: l10n.tr('nowPlaying'),
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: artworkSize,
                        height: artworkSize,
                        decoration: BoxDecoration(
                          color: style == PlayerStyle.vinyl
                              ? const Color(0xFF17171A)
                              : colors.primaryContainer,
                          borderRadius: BorderRadius.circular(
                            style == PlayerStyle.vinyl
                                ? artworkSize / 2
                                : style == PlayerStyle.immersive
                                ? 24
                                : 20,
                          ),
                          boxShadow: style == PlayerStyle.minimal
                              ? const []
                              : [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                        ),
                        child: Center(
                          child: Icon(
                            Icons.album_rounded,
                            size: style == PlayerStyle.vinyl
                                ? artworkSize * 0.58
                                : 44,
                            color: style == PlayerStyle.vinyl
                                ? colors.primaryContainer
                                : colors.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.xs),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tr('previewTrackTitle'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelMedium,
                            ),
                            Text(
                              l10n.tr('previewTrackArtist'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.favorite_rounded,
                        size: 14,
                        color: colors.primary,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.smMd),
                const _PreviewIcons([
                  Icons.lyrics_outlined,
                  Icons.speed_rounded,
                  Icons.equalizer_rounded,
                  Icons.bedtime_outlined,
                  Icons.queue_music_rounded,
                ]),
                const SizedBox(height: AppSpacing.sm),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      LinearProgressIndicator(value: 0.42, minHeight: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('1:24', style: TextStyle(fontSize: 9)),
                          Text('3:20', style: TextStyle(fontSize: 9)),
                        ],
                      ),
                      SizedBox(height: AppSpacing.smMd),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Icon(Icons.shuffle_rounded, size: 16),
                      const Icon(Icons.skip_previous_rounded, size: 16),
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: colors.primary,
                        foregroundColor: colors.onPrimary,
                        child: const Icon(Icons.play_arrow_rounded, size: 18),
                      ),
                      const Icon(Icons.skip_next_rounded, size: 16),
                      const Icon(Icons.repeat_rounded, size: 16),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.smMd),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewIcons extends StatelessWidget {
  const _PreviewIcons(this.icons);

  final List<IconData> icons;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
    children: [for (final icon in icons) Icon(icon, size: 16)],
  );
}

class _PreviewHeader extends StatelessWidget {
  const _PreviewHeader({required this.label, this.color});

  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: color),
      Flexible(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
        ),
      ),
      Icon(Icons.auto_awesome_mosaic_outlined, size: 16, color: color),
    ],
  );
}
