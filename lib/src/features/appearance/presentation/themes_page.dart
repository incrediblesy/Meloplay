import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/app_segmented_button.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';

import 'widgets/theme_accent_tile.dart';
import 'widgets/theme_live_preview_card.dart';

class ThemesPage extends StatelessWidget {
  const ThemesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, state) {
        return ThemedScaffold(
          title: l10n.tr('themes'),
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

              // 1. Theme mode & AMOLED surface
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
              _GroupedSwitchCard(
                children: [
                  _SwitchEntry(
                    icon: Icons.contrast_rounded,
                    title: l10n.tr('amoledBlack'),
                    subtitle: l10n.tr('amoledBlackSub'),
                    value: state.amoledBlack,
                    onChanged: state.themeMode == ThemeMode.light
                        ? null
                        : (value) => context.read<ThemeBloc>().add(
                            ToggleAmoledBlack(value),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              // 2. Color source & Accent presets
              _sectionLabel(l10n.tr('colorSourceSection'), colorScheme),
              const SizedBox(height: AppSpacing.sm),
              _GroupedSwitchCard(
                children: [
                  _SwitchEntry(
                    icon: Icons.auto_awesome_rounded,
                    title: l10n.tr('materialYou'),
                    subtitle: l10n.tr('materialYouSub'),
                    value: state.useDynamicColor,
                    onChanged: (value) => context.read<ThemeBloc>().add(
                      ToggleDynamicColor(value),
                    ),
                  ),
                  _SwitchEntry(
                    icon: Icons.palette_outlined,
                    title: l10n.tr('followNowPlaying'),
                    subtitle: l10n.tr('followNowPlayingSub'),
                    value: state.useArtworkColor,
                    onChanged: (value) => context.read<ThemeBloc>().add(
                      ToggleArtworkColor(value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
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
                  child: Column(
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final crossAxisCount = constraints.maxWidth >= 600
                              ? 3
                              : 2;
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 2.65,
                                ),
                            itemCount: AppAccents.values.length,
                            itemBuilder: (context, index) {
                              final accent = AppAccents.values[index];
                              final isSelected =
                                  state.customSeedColorValue == null &&
                                  state.accentName == accent.name;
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
                      const SizedBox(height: AppSpacing.sm),
                      _CustomSeedColorCard(state: state),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              Center(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      context.read<ThemeBloc>().add(ResetAppearanceDefaults()),
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: Text(l10n.tr('resetToDefault')),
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

class _SwitchEntry {
  const _SwitchEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
}

class _GroupedSwitchCard extends StatelessWidget {
  const _GroupedSwitchCard({required this.children});

  final List<_SwitchEntry> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: ThemeColors.cardSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(color: ThemeColors.borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 52,
                color: colorScheme.outlineVariant.withValues(
                  alpha: isDark ? 0.16 : 0.3,
                ),
              ),
            SwitchListTile(
              dense: true,
              value: children[i].value,
              onChanged: children[i].onChanged,
              secondary: Icon(
                children[i].icon,
                size: AppSizing.iconMd,
                color: colorScheme.primary,
              ),
              title: Text(
                children[i].title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                children[i].subtitle,
                style: TextStyle(
                  fontSize: AppSizing.caption,
                  color: colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomSeedColorCard extends StatelessWidget {
  const _CustomSeedColorCard({required this.state});

  final ThemeState state;

  static int? _parseHexColor(String raw) {
    final cleaned = raw.trim().replaceFirst('#', '');
    if (cleaned.length != 6) return null;
    final parsed = int.tryParse(cleaned, radix: 16);
    if (parsed == null) return null;
    return 0xFF000000 | parsed;
  }

  static String _formatHex(int colorValue) =>
      '#${(colorValue & 0x00FFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Future<void> _pickCustomColor(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final initial = state.customSeedColorValue != null
        ? _formatHex(state.customSeedColorValue!)
        : '#7C3AED';
    final entered = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('customAccent'),
      hintText: l10n.tr('customAccentHint'),
      initialValue: initial,
      confirmLabel: l10n.tr('apply'),
    );
    if (entered == null || !context.mounted) return;
    final parsed = _parseHexColor(entered);
    if (parsed != null) {
      context.read<ThemeBloc>().add(SetCustomSeedColor(parsed));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final hasCustom = state.customSeedColorValue != null;
    final previewColor = hasCustom
        ? Color(state.customSeedColorValue!)
        : colorScheme.primary;

    return Material(
      color: ThemeColors.cardSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: BorderSide(
          color: hasCustom
              ? colorScheme.primary
              : ThemeColors.borderColor(context),
          width: hasCustom ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        dense: true,
        onTap: () => _pickCustomColor(context),
        leading: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: previewColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: colorScheme.onSurface.withValues(alpha: 0.2),
            ),
          ),
        ),
        title: Text(
          l10n.tr('customAccent'),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          hasCustom
              ? _formatHex(state.customSeedColorValue!)
              : l10n.tr('customAccentSub'),
          style: TextStyle(
            fontSize: AppSizing.caption,
            color: colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        trailing: hasCustom
            ? TextButton(
                onPressed: () =>
                    context.read<ThemeBloc>().add(SetCustomSeedColor(null)),
                child: Text(l10n.tr('resetAccent')),
              )
            : Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurface.withValues(alpha: 0.45),
              ),
      ),
    );
  }
}
