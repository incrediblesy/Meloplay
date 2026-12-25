import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/platform/app_icon_service.dart';
import 'package:meloplay/src/core/services/concurrency/exclusive_mutation_runner.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

String appIconLabel(BuildContext context, AppIconVariant variant) {
  final l10n = AppLocalizations.of(context);
  final key = switch (variant) {
    AppIconVariant.defaultIcon => 'appIconViolet',
    AppIconVariant.midnight => 'appIconMidnight',
    AppIconVariant.emerald => 'appIconEmerald',
    AppIconVariant.sunset => 'appIconSunset',
  };
  return l10n.tr(key);
}

class AppIconPicker extends StatefulWidget {
  const AppIconPicker({super.key});

  @override
  State<AppIconPicker> createState() => _AppIconPickerState();
}

class _AppIconPickerState extends State<AppIconPicker> {
  AppIconVariant _selected = AppIconVariant.defaultIcon;
  bool _isApplying = false;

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
    if (variant == _selected || _isApplying) return;
    final previous = _selected;
    setState(() {
      _selected = variant;
      _isApplying = true;
    });
    try {
      final coordinator = AppScope.maybe<ExclusiveMutationRunner>(context);
      final bool changed;
      if (coordinator == null) {
        changed = await AppIconService.setIcon(variant);
      } else {
        changed = await coordinator.runExclusive(
          () => AppIconService.setIcon(variant),
        );
      }
      if (!changed) {
        throw StateError('Could not change app icon');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _selected = previous);
      AppSnackBar.show(
        context,
        AppLocalizations.of(context).tr('appIconChangeFailed'),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isApplying = false);
    }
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
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Semantics(
              selected: isSelected,
              button: true,
              label: appIconLabel(context, variant),
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.card),
                onTap: _isApplying ? null : () => unawaited(_select(variant)),
                child: AnimatedContainer(
                  duration: AppMotion.resolve(
                    context,
                    const Duration(milliseconds: 200),
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.smLg,
                  ),
                  decoration: BoxDecoration(
                    color: ThemeColors.cardSurface(context),
                    borderRadius: BorderRadius.circular(AppRadius.card),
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
                        width: AppSizing.miniPlayerArtwork,
                        height: AppSizing.miniPlayerArtwork,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: colors,
                          ),
                          borderRadius: BorderRadius.circular(
                            AppRadius.artworkSm,
                          ),
                        ),
                        child: const Icon(
                          Icons.music_note_rounded,
                          color: AppArtworkColors.foreground,
                          size: AppSizing.iconLg,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xsSm),
                      Text(
                        appIconLabel(context, variant),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppSizing.font11,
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
          ),
        );
      }).toList(),
    );
  }
}
