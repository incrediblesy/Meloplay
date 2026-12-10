import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';

/// Compact live bottom sheet triggered directly from [PlayerPage] so users can
/// switch between Classic, Immersive, Minimal, and Vinyl while watching the
/// active Now Playing screen update behind the sheet.
Future<void> showPlayerStyleSheet(BuildContext context) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    barrierColor: Colors.black26,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) => const _PlayerStyleSheetBody(),
  );
}

class _PlayerStyleSheetBody extends StatelessWidget {
  const _PlayerStyleSheetBody();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return BlocBuilder<ThemeBloc, ThemeState>(
      builder: (context, state) {
        final options = [
          (
            style: PlayerStyle.classic,
            icon: Icons.crop_square_rounded,
            label: l10n.tr('playerStyleClassic'),
          ),
          (
            style: PlayerStyle.immersive,
            icon: Icons.fullscreen_rounded,
            label: l10n.tr('playerStyleImmersive'),
          ),
          (
            style: PlayerStyle.minimal,
            icon: Icons.view_agenda_outlined,
            label: l10n.tr('playerLayoutMinimal'),
          ),
          (
            style: PlayerStyle.vinyl,
            icon: Icons.album_rounded,
            label: l10n.tr('playerStyleVinyl'),
          ),
        ];

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            10,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: colorScheme.onSurface.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.tr('playerStyle'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      Navigator.of(context)
                          .pushNamed(AppRouter.playerAppearanceRoute);
                    },
                    icon: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(l10n.tr('playerAppearance')),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.8,
                children: [
                  for (final opt in options)
                    _QuickStyleTile(
                      icon: opt.icon,
                      label: opt.label,
                      isSelected: state.playerStyle == opt.style,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        context.read<ThemeBloc>().add(
                          ChangePlayerStyle(opt.style),
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickStyleTile extends StatelessWidget {
  const _QuickStyleTile({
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
    return Material(
      color: isSelected
          ? colorScheme.primary.withValues(alpha: 0.14)
          : ThemeColors.surfaceSubtle(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: isSelected
            ? BorderSide(
                color: colorScheme.primary.withValues(alpha: 0.72),
                width: 1.5,
              )
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
