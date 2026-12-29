import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/appearance/presentation/widgets/player_style_preview_card.dart';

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
              AppSpacing.viewTop,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            children: [
              PlayerStylePreviewCard(state: state),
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
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.mdSm,
                  AppSpacing.smMd,
                  AppSpacing.mdSm,
                  AppSpacing.xs,
                ),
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
                        const SizedBox(width: AppSpacing.smLg),
                        Expanded(
                          child: Text(
                            l10n.tr('backgroundIntensity'),
                            style: TextStyle(
                              fontSize: AppSizing.font14,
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
                            fontSize: AppSizing.font12,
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
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.smMd,
                      ),
                      secondary: Icon(
                        Icons.format_color_fill_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        l10n.tr('solidPlayerBg'),
                        style: const TextStyle(
                          fontSize: AppSizing.font14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.tr('solidPlayerBgSub'),
                        style: TextStyle(
                          fontSize: AppSizing.font12,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                      value: state.playerBackgroundSolid,
                      onChanged: (v) => context.read<ThemeBloc>().add(
                        TogglePlayerBackgroundSolid(v),
                      ),
                    ),
                    Divider(
                      height: AppSizing.strokeThin,
                      indent: AppSizing.size56,
                      endIndent: AppSpacing.mdSm,
                      color: ThemeColors.dividerSubtle(context),
                    ),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.smMd,
                      ),
                      secondary: Icon(
                        Icons.dock_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        l10n.tr('floatingMiniPlayer'),
                        style: const TextStyle(
                          fontSize: AppSizing.font14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.tr('floatingMiniPlayerSub'),
                        style: TextStyle(
                          fontSize: AppSizing.font12,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ),
                      value: state.floatingMiniPlayer,
                      onChanged: (v) => context.read<ThemeBloc>().add(
                        ToggleFloatingMiniPlayer(v),
                      ),
                    ),
                    Divider(
                      height: AppSizing.strokeThin,
                      indent: AppSizing.size56,
                      endIndent: AppSpacing.mdSm,
                      color: ThemeColors.dividerSubtle(context),
                    ),
                    SwitchListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.smMd,
                      ),
                      secondary: Icon(
                        Icons.queue_music_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        l10n.tr('showMiniPlayerQueue'),
                        style: const TextStyle(
                          fontSize: AppSizing.font14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        l10n.tr('showMiniPlayerQueueSub'),
                        style: TextStyle(
                          fontSize: AppSizing.font12,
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
                width: AppSizing.strokeMedium,
              )
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.smMd,
            vertical: AppSpacing.smLg,
          ),
          child: Row(
            children: [
              Container(
                width: AppSizing.size30,
                height: AppSizing.size30,
                decoration: BoxDecoration(
                  color: isSelected
                      ? colorScheme.primary.withValues(alpha: 0.22)
                      : colorScheme.onSurface.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  icon,
                  size: AppSizing.size16,
                  color: isSelected
                      ? colorScheme.primary
                      : ThemeColors.onSurfaceMuted(context),
                ),
              ),
              const SizedBox(width: AppSpacing.smLg),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppSizing.font13,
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
