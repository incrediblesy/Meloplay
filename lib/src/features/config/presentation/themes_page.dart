import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/layout/app_segmented_button.dart';
import 'package:meloplay/src/core/shared/layout/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/config/presentation/widgets/theme_appearance_widgets.dart';

class ThemesPage extends StatelessWidget {
  const ThemesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, state) {
        return ThemedScaffold(
          title: l10n.tr('appearance'),
          body: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              6,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            children: [
              const ThemeLivePreviewCard(),
              const SizedBox(height: AppSpacing.md),
              _sectionLabel(l10n.tr('themeMode'), colorScheme),
              const SizedBox(height: AppSpacing.sm),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: appSegmentedButtonStyle(context),
                segments: [
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    label: Text(
                      l10n.tr('system'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    icon: const Icon(
                      Icons.brightness_auto_rounded,
                      size: AppSizing.iconSm,
                    ),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    label: Text(
                      l10n.tr('light'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    icon: const Icon(
                      Icons.light_mode_rounded,
                      size: AppSizing.iconSm,
                    ),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    label: Text(
                      l10n.tr('dark'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    icon: const Icon(
                      Icons.dark_mode_rounded,
                      size: AppSizing.iconSm,
                    ),
                  ),
                ],
                selected: {state.themeMode},
                onSelectionChanged: (selection) {
                  context.read<ThemeBloc>().add(
                    ChangeThemeMode(selection.first),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.smMd),
              Material(
                color: ThemeColors.cardSurface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  side: BorderSide(color: ThemeColors.borderColor(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  dense: true,
                  value: state.amoledBlack,
                  onChanged: state.themeMode == ThemeMode.light
                      ? null
                      : (value) => context.read<ThemeBloc>().add(
                          ToggleAmoledBlack(value),
                        ),
                  secondary: Icon(
                    Icons.contrast_rounded,
                    size: AppSizing.iconMd,
                    color: colorScheme.primary,
                  ),
                  title: Text(
                    l10n.tr('amoledBlack'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    l10n.tr('amoledBlackSub'),
                    style: TextStyle(
                      fontSize: AppSizing.caption,
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Material(
                color: ThemeColors.cardSurface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  side: BorderSide(color: ThemeColors.borderColor(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  dense: true,
                  value: state.useDynamicColor,
                  onChanged: (value) =>
                      context.read<ThemeBloc>().add(ToggleDynamicColor(value)),
                  secondary: Icon(
                    Icons.auto_awesome_rounded,
                    size: AppSizing.iconMd,
                    color: colorScheme.primary,
                  ),
                  title: Text(
                    l10n.tr('materialYou'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    l10n.tr('materialYouSub'),
                    style: TextStyle(
                      fontSize: AppSizing.caption,
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Material(
                color: ThemeColors.cardSurface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  side: BorderSide(color: ThemeColors.borderColor(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  dense: true,
                  value: state.useArtworkColor,
                  onChanged: (value) =>
                      context.read<ThemeBloc>().add(ToggleArtworkColor(value)),
                  secondary: Icon(
                    Icons.palette_outlined,
                    size: AppSizing.iconMd,
                    color: colorScheme.primary,
                  ),
                  title: Text(
                    l10n.tr('followNowPlaying'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    l10n.tr('followNowPlayingSub'),
                    style: TextStyle(
                      fontSize: AppSizing.caption,
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _sectionLabel(l10n.tr('accentColor'), colorScheme),
              if (state.useDynamicColor || state.useArtworkColor) ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.xs),
                  child: Text(
                    l10n.tr('themesOverrideHint'),
                    style: TextStyle(
                      fontSize: AppSizing.caption,
                      color: colorScheme.onSurface.withValues(alpha: 0.65),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
              IgnorePointer(
                ignoring: state.useDynamicColor || state.useArtworkColor,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 220),
                  opacity: (state.useDynamicColor || state.useArtworkColor)
                      ? 0.42
                      : 1.0,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final crossAxisCount = constraints.maxWidth >= 600
                          ? 3
                          : 2;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 2.65,
                        ),
                        itemCount: AppAccents.values.length,
                        itemBuilder: (context, index) {
                          final accent = AppAccents.values[index];
                          final isSelected = state.accentName == accent.name;
                          return ThemeAccentTile(
                            accent: accent,
                            isSelected: isSelected,
                            onTap: () => context.read<ThemeBloc>().add(
                              ChangeAccent(accent.name),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _sectionLabel(l10n.tr('appIcon'), colorScheme),
              const SizedBox(height: AppSpacing.sm),
              const AppIconPicker(),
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
