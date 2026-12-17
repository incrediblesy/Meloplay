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
    if (style == PlayerStyle.minimal) return const _MinimalStylePreview();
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
      PlayerStyle.classic => 170.0,
      PlayerStyle.vinyl => 104.0,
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
            height: style == PlayerStyle.classic ? 376 : 330,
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
                      const Icon(Icons.favorite_border_rounded, size: 14),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.smMd),
                _PreviewDock([
                  (Icons.lyrics_outlined, l10n.tr('lyrics')),
                  (Icons.speed_rounded, '1×'),
                  (Icons.equalizer_rounded, l10n.tr('eq')),
                  (Icons.bedtime_outlined, l10n.tr('timer')),
                  (Icons.info_outline_rounded, l10n.tr('info')),
                ]),
                const SizedBox(height: AppSpacing.xs),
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
                      SizedBox(height: 4),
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
                const SizedBox(height: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.tr('upNext'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall,
                        ),
                      ),
                      const Icon(Icons.queue_music_rounded, size: 14),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MinimalStylePreview extends StatelessWidget {
  const _MinimalStylePreview();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    return Semantics(
      label: l10n.tr('playerAppearance'),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Center(
          child: Container(
            width: 196,
            height: 330,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              children: [
                _PreviewHeader(label: l10n.tr('playerLayoutMinimal')),
                Expanded(
                  child: Align(
                    alignment: const Alignment(0, 0.22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: colors.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(Icons.album_outlined, size: 18),
                            ),
                            const SizedBox(width: 6),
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
                            const Icon(Icons.favorite_border_rounded, size: 14),
                          ],
                        ),
                        const SizedBox(height: 10),
                        const LinearProgressIndicator(
                          value: 0.42,
                          minHeight: 2,
                        ),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('1:24', style: TextStyle(fontSize: 9)),
                            Text('3:20', style: TextStyle(fontSize: 9)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Icon(Icons.shuffle_rounded, size: 16),
                            const Icon(Icons.skip_previous_rounded, size: 16),
                            CircleAvatar(
                              radius: 15,
                              backgroundColor: colors.primary,
                              foregroundColor: colors.onPrimary,
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                size: 18,
                              ),
                            ),
                            const Icon(Icons.skip_next_rounded, size: 16),
                            const Icon(Icons.repeat_rounded, size: 16),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            for (final (icon, label) in [
                              (Icons.lyrics_outlined, l10n.tr('lyrics')),
                              (
                                Icons.queue_music_rounded,
                                l10n.tr('queueLabel'),
                              ),
                              (Icons.more_horiz_rounded, l10n.tr('playerMore')),
                            ])
                              Expanded(
                                child: Column(
                                  children: [
                                    Icon(icon, size: 12),
                                    Text(
                                      label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 8),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewDock extends StatelessWidget {
  const _PreviewDock(this.actions);

  final List<(IconData, String)> actions;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (icon, label) in actions)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Column(
                  children: [
                    Icon(icon, size: 12),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 8),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
    ],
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
