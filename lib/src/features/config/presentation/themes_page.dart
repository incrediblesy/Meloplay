import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/app_icon_service.dart';
import 'package:meloplay/src/core/shared/app_segmented_button.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/app_accent.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';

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
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
            children: [
              const _LivePreviewCard(),
              const SizedBox(height: 16),
              _sectionLabel(l10n.tr('themeMode'), colorScheme),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: appSegmentedButtonStyle(context),
                segments: [
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    label: Text(l10n.tr('system')),
                    icon: const Icon(Icons.brightness_auto_rounded, size: 18),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    label: Text(l10n.tr('light')),
                    icon: const Icon(Icons.light_mode_rounded, size: 18),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    label: Text(l10n.tr('dark')),
                    icon: const Icon(Icons.dark_mode_rounded, size: 18),
                  ),
                ],
                selected: {state.themeMode},
                onSelectionChanged: (selection) {
                  context.read<ThemeBloc>().add(
                    ChangeThemeMode(selection.first),
                  );
                },
              ),
              const SizedBox(height: 12),
              Material(
                color: ThemeColors.cardSurface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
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
                        size: 20,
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
                          fontSize: 12,
                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
              const SizedBox(height: 8),
              Material(
                color: ThemeColors.cardSurface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: ThemeColors.borderColor(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: SwitchListTile(
                  dense: true,
                  value: state.useDynamicColor,
                  onChanged: (value) => context.read<ThemeBloc>().add(
                    ToggleDynamicColor(value),
                  ),
                  secondary: Icon(
                    Icons.auto_awesome_rounded,
                    size: 20,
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
                      fontSize: 12,
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _sectionLabel(l10n.tr('accentColor'), colorScheme),
              const SizedBox(height: 8),
              AnimatedOpacity(
                opacity: state.useDynamicColor ? 0.45 : 1.0,
                duration: const Duration(milliseconds: 200),
                child: IgnorePointer(
                  ignoring: state.useDynamicColor,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final crossAxisCount = constraints.maxWidth >= 900
                          ? 4
                          : constraints.maxWidth >= 560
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
                          return _AccentTile(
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
              _sectionLabel(l10n.tr('appIcon').toUpperCase(), colorScheme),
              const SizedBox(height: 8),
              const _AppIconPicker(),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String text, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
          color: colorScheme.primary,
        ),
      ),
    );
  }
}

class _LivePreviewCard extends StatelessWidget {
  const _LivePreviewCard();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ThemeColors.miniPlayerSurface(context),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.music_note_rounded,
                  color: colorScheme.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Midnight Drive',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Text(
                      'Meloplay Preview',
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary,
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 20,
                  color: colorScheme.onPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: 0.62,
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

class _AccentTile extends StatelessWidget {
  const _AccentTile({
    required this.accent,
    required this.isSelected,
    required this.onTap,
  });

  final AppAccent accent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: isSelected
          ? accent.seedColor.withValues(alpha: 0.16)
          : ThemeColors.cardSurface(context),
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: isSelected
                  ? accent.seedColor
                  : ThemeColors.borderColor(context),
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.seedColor,
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: Colors.white,
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  accent.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: colorScheme.onSurface,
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

class _AppIconPicker extends StatefulWidget {
  const _AppIconPicker();

  @override
  State<_AppIconPicker> createState() => _AppIconPickerState();
}

class _AppIconPickerState extends State<_AppIconPicker> {
  AppIconVariant _selected = AppIconVariant.defaultIcon;

  @override
  void initState() {
    super.initState();
    unawaited(_loadCurrent());
  }

  Future<void> _loadCurrent() async {
    final current = await AppIconService.getCurrentIcon();
    if (!mounted) return;
    setState(() => _selected = current);
  }

  Future<void> _select(AppIconVariant variant) async {
    if (variant == _selected) return;
    setState(() => _selected = variant);
    await AppIconService.setIcon(variant);
  }

  static List<Color> _gradientFor(AppIconVariant variant) {
    switch (variant) {
      case AppIconVariant.defaultIcon:
        return const [Color(0xFF4C1D95), Color(0xFF8B5CF6)];
      case AppIconVariant.midnight:
        return const [Color(0xFF050508), Color(0xFF27273D)];
      case AppIconVariant.emerald:
        return const [Color(0xFF064E3B), Color(0xFF10B981)];
      case AppIconVariant.sunset:
        return const [Color(0xFF9F1239), Color(0xFFF97316)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: AppIconVariant.values.map((variant) {
        final isSelected = variant == _selected;
        final colors = _gradientFor(variant);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => unawaited(_select(variant)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: ThemeColors.cardSurface(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isSelected
                        ? colorScheme.primary
                        : ThemeColors.borderColor(context),
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: colors,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.music_note_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      variant.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
