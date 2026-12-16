import 'package:material_ui/material_ui.dart';

import 'dart:async';

import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/appearance/data/app_icon_service.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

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
      final coordinator = sl.isRegistered<StorageMutationCoordinator>()
          ? sl<StorageMutationCoordinator>()
          : null;
      if (coordinator == null) {
        await AppIconService.setIcon(variant);
      } else {
        await coordinator.runExclusive(() => AppIconService.setIcon(variant));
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
              label: variant.label,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.card),
                onTap: _isApplying ? null : () => unawaited(_select(variant)),
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(vertical: 10),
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
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.music_note_rounded,
                          color: Colors.white,
                          size: AppSizing.iconLg,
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
          ),
        );
      }).toList(),
    );
  }
}
