import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/layout/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';

/// Dedicated Player Appearance settings page owning player layout style,
/// background blur intensity, solid background toggle, and floating mini-player.
class PlayerAppearancePage extends StatelessWidget {
  const PlayerAppearancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, state) {
        return ThemedScaffold(
          title: l10n.tr('playerAppearance'),
          body: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              8,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              _PlayerStylePreviewCard(state: state),
              const SizedBox(height: AppSpacing.lg),

              _sectionLabel(l10n.tr('playerStyle'), colorScheme),
              const SizedBox(height: AppSpacing.sm),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.75,
                children: [
                  _StyleOptionTile(
                    icon: Icons.crop_square_rounded,
                    label: l10n.tr('playerStyleClassic'),
                    isSelected: state.playerStyle == PlayerStyle.classic,
                    onTap: () => context.read<ThemeBloc>().add(
                      ChangePlayerStyle(PlayerStyle.classic),
                    ),
                  ),
                  _StyleOptionTile(
                    icon: Icons.fullscreen_rounded,
                    label: l10n.tr('playerStyleImmersive'),
                    isSelected: state.playerStyle == PlayerStyle.immersive,
                    onTap: () => context.read<ThemeBloc>().add(
                      ChangePlayerStyle(PlayerStyle.immersive),
                    ),
                  ),
                  _StyleOptionTile(
                    icon: Icons.view_agenda_outlined,
                    label: l10n.tr('playerLayoutMinimal'),
                    isSelected: state.playerStyle == PlayerStyle.minimal,
                    onTap: () => context.read<ThemeBloc>().add(
                      ChangePlayerStyle(PlayerStyle.minimal),
                    ),
                  ),
                  _StyleOptionTile(
                    icon: Icons.album_rounded,
                    label: l10n.tr('playerStyleVinyl'),
                    isSelected: state.playerStyle == PlayerStyle.vinyl,
                    onTap: () => context.read<ThemeBloc>().add(
                      ChangePlayerStyle(PlayerStyle.vinyl),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // Background intensity
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                decoration: BoxDecoration(
                  color: ThemeColors.surfaceSubtle(context),
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.blur_on_rounded,
                          size: AppSizing.iconMd,
                          color: state.playerBackgroundSolid
                              ? ThemeColors.onSurfaceMuted(context)
                              : colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.tr('backgroundIntensity'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: state.playerBackgroundSolid
                                  ? ThemeColors.onSurfaceMuted(context)
                                  : colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Text(
                          '${(state.playerBackgroundIntensity * 100).round()}%',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: state.playerBackgroundSolid
                                ? ThemeColors.onSurfaceMuted(context)
                                : colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: state.playerBackgroundIntensity,
                      min: 0.0,
                      max: 1.0,
                      divisions: 10,
                      onChanged: state.playerBackgroundSolid
                          ? null
                          : (v) => context.read<ThemeBloc>().add(
                              ChangePlayerBackgroundIntensity(v),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // Player & Mini-player toggles
              Material(
                color: ThemeColors.surfaceSubtle(context),
                borderRadius: BorderRadius.circular(AppRadius.card),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: Icon(
                        Icons.format_color_fill_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        l10n.tr('solidPlayerBg'),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.tr('solidPlayerBgSub'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                      value: state.playerBackgroundSolid,
                      onChanged: (v) => context.read<ThemeBloc>().add(
                        TogglePlayerBackgroundSolid(v),
                      ),
                    ),
                    Divider(
                      height: 1,
                      indent: 56,
                      endIndent: 14,
                      color: ThemeColors.dividerSubtle(context),
                    ),
                    SwitchListTile(
                      secondary: Icon(
                        Icons.dock_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        l10n.tr('floatingMiniPlayer'),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.tr('floatingMiniPlayerSub'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                      value: state.floatingMiniPlayer,
                      onChanged: (v) => context.read<ThemeBloc>().add(
                        ToggleFloatingMiniPlayer(v),
                      ),
                    ),
                    Divider(
                      height: 1,
                      indent: 56,
                      endIndent: 14,
                      color: ThemeColors.dividerSubtle(context),
                    ),
                    SwitchListTile(
                      secondary: Icon(
                        Icons.queue_music_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        l10n.tr('showMiniPlayerQueue'),
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.tr('showMiniPlayerQueueSub'),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                      value: state.showMiniPlayerQueue,
                      onChanged: (v) => context.read<ThemeBloc>().add(
                        ToggleMiniPlayerQueue(v),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String text, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.xs),
      child: Text(
        text,
        style: TextStyle(
          fontSize: AppSizing.caption,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: colorScheme.primary,
        ),
      ),
    );
  }
}

class _StyleOptionTile extends StatelessWidget {
  const _StyleOptionTile({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bg = isSelected
        ? colorScheme.primary.withValues(alpha: 0.14)
        : ThemeColors.surfaceSubtle(context);

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: isSelected
            ? BorderSide(
                color: colorScheme.primary.withValues(alpha: 0.7),
                width: 1.5,
              )
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: isSelected
                      ? colorScheme.primary.withValues(alpha: 0.22)
                      : colorScheme.onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: isSelected
                      ? colorScheme.primary
                      : ThemeColors.onSurfaceMuted(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pure, non-interactive vertical Now Playing phone-frame preview that visually
/// differentiates Classic, Immersive, Minimal, and Vinyl layouts alongside
/// [playerBackgroundSolid] and [playerBackgroundIntensity] (P04).
class _PlayerStylePreviewCard extends StatelessWidget {
  const _PlayerStylePreviewCard({required this.state});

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
                          // Artwork stage (Classic / Minimal / Vinyl)
                          if (isVinyl)
                            SizedBox(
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
                                        color: Colors.white.withValues(
                                          alpha: 0.16,
                                        ),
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
                                              colorScheme.primary.withValues(
                                                alpha: 0.75,
                                              ),
                                              colorScheme.tertiary.withValues(
                                                alpha: 0.55,
                                              ),
                                            ],
                                          ),
                                          border: Border.all(
                                            color: Colors.white.withValues(
                                              alpha: 0.22,
                                            ),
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
                                                color: Colors.white.withValues(
                                                  alpha: 0.35,
                                                ),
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
                                          color: Colors.white.withValues(
                                            alpha: 0.5,
                                          ),
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else if (!isImmersive)
                            Container(
                              width: isMinimal ? 82 : 108,
                              height: isMinimal ? 82 : 108,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    colorScheme.primary.withValues(
                                      alpha: isMinimal ? 0.28 : 0.65,
                                    ),
                                    colorScheme.tertiary.withValues(
                                      alpha: isMinimal ? 0.16 : 0.45,
                                    ),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(
                                  isMinimal ? 12 : 16,
                                ),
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
                                color: colorScheme.onPrimary.withValues(
                                  alpha: 0.9,
                                ),
                              ),
                            ),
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
