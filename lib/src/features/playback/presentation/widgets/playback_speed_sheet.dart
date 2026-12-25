import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Opens the playback speed selector bottom sheet.
void showPlaybackSpeedSheet(
  BuildContext context, {
  required double currentSpeed,
  required List<double> speedOptions,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  final l10n = AppLocalizations.of(context);
  showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('playbackSpeed'),
    subtitle: l10n.tr('playbackSpeedSub'),
    builder: (sheetContext) => Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: speedOptions.map((option) {
        final selected = (option - currentSpeed).abs() < 0.01;
        return ChoiceChip(
          label: Text('${option}x'),
          selected: selected,
          showCheckmark: false,
          selectedColor: colorScheme.primary,
          backgroundColor: colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.45,
          ),
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.artworkSm),
          ),
          labelStyle: TextStyle(
            fontSize: AppSizing.font13,
            fontWeight: FontWeight.w600,
            color: selected ? colorScheme.onPrimary : colorScheme.onSurface,
          ),
          onSelected: (_) {
            HapticFeedback.selectionClick();
            context.read<PlayerBloc>().add(PlayerSetSpeed(option));
            Navigator.of(sheetContext).pop();
          },
        );
      }).toList(),
    ),
  );
}
