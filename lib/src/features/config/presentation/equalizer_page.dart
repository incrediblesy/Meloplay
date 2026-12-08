import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/layout/empty_state_view.dart';
import 'package:meloplay/src/core/shared/layout/themed_scaffold.dart';
import 'package:meloplay/src/core/shared/sheets/app_dialog.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/config/bloc/equalizer/equalizer_cubit.dart';

class EqualizerPage extends StatefulWidget {
  const EqualizerPage({super.key});

  @override
  State<EqualizerPage> createState() => _EqualizerPageState();
}

class _EqualizerPageState extends State<EqualizerPage> {
  @override
  void initState() {
    super.initState();
    context.read<EqualizerCubit>().loadEqualizer();
  }

  String _formatFrequency(double hz) {
    if (hz >= 1000) {
      final khz = hz / 1000;
      return '${khz.toStringAsFixed(khz.truncateToDouble() == khz ? 0 : 1)} kHz';
    }
    return '${hz.round()} Hz';
  }

  Future<void> _promptSavePreset() async {
    final l10n = AppLocalizations.of(context);
    final name = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('savePreset'),
      hintText: l10n.tr('presetNameHint'),
      confirmLabel: l10n.tr('save'),
    );
    if (name == null || !mounted) return;
    final saved = await context.read<EqualizerCubit>().saveCustomPreset(name);
    if (!mounted) return;
    AppSnackBar.show(
      context,
      saved
          ? '${l10n.tr('savedPreset')} "${name.trim()}"'
          : l10n.tr('presetNameInvalid'),
      isError: !saved,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<EqualizerCubit, EqualizerState>(
      listener: (context, state) {
        if (state.status == EqualizerStatus.error &&
            state.errorMessage != null) {
          AppSnackBar.show(context, state.errorMessage!, isError: true);
        }
      },
      builder: (context, state) {
        final isFlat =
            state.bands.isEmpty ||
            state.bands.every((b) => b.gain.abs() < 0.05);
        return ThemedScaffold(
          title: AppLocalizations.of(context).tr('equalizer'),
          actions: [
            if (state.status == EqualizerStatus.loaded)
              IconButton(
                tooltip: AppLocalizations.of(context).tr('reset'),
                icon: const Icon(Icons.refresh),
                onPressed: state.enabled && !isFlat
                    ? () {
                        HapticFeedback.selectionClick();
                        context.read<EqualizerCubit>().reset();
                        AppSnackBar.show(
                          context,
                          AppLocalizations.of(context).tr('equalizerReset'),
                        );
                      }
                    : null,
              ),
          ],
          body: _buildBody(context, state),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, EqualizerState state) {
    if (state.status == EqualizerStatus.loading ||
        state.status == EqualizerStatus.initial) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.status == EqualizerStatus.unsupported ||
        (state.status == EqualizerStatus.error && state.bands.isEmpty)) {
      final l10n = AppLocalizations.of(context);
      return EmptyStateView(
        icon: Icons.equalizer_rounded,
        title: l10n.tr('equalizerUnavailable'),
        subtitle: state.errorMessage ?? l10n.tr('equalizerUnavailableSub'),
        action: FilledButton.tonalIcon(
          onPressed: () => context.read<EqualizerCubit>().loadEqualizer(),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.tr('retry')),
        ),
      );
    }

    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Enable toggle card
        Material(
          color: ThemeColors.surfaceColor(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: ThemeColors.borderColor(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            dense: true,
            title: Text(
              l10n.tr('enableEqualizer'),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              state.enabled ? l10n.tr('active') : l10n.tr('bypassed'),
              style: TextStyle(
                fontSize: 12,
                color: ThemeColors.iconColor(context),
              ),
            ),
            value: state.enabled,
            onChanged: (value) {
              context.read<EqualizerCubit>().toggleEnabled(value);
            },
          ),
        ),

        const SizedBox(height: AppSpacing.md),

        // Presets
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.tr('presets'),
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            if (state.enabled)
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: _promptSavePreset,
                icon: const Icon(Icons.bookmark_add_outlined, size: 17),
                label: Text(l10n.tr('savePreset')),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            ...EqualizerCubit.presets.keys.map((preset) {
              final isSelected = state.selectedPreset == preset;
              return ChoiceChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(preset, style: const TextStyle(fontSize: 12.5)),
                selected: isSelected,
                onSelected: state.enabled
                    ? (_) => context.read<EqualizerCubit>().applyPreset(preset)
                    : null,
              );
            }),
            ...state.customPresets.keys.map((preset) {
              final isSelected = state.selectedPreset == preset;
              return InputChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(preset, style: const TextStyle(fontSize: 12.5)),
                selected: isSelected,
                deleteIcon: const Icon(Icons.close_rounded, size: 15),
                onDeleted: () =>
                    context.read<EqualizerCubit>().deleteCustomPreset(preset),
                onSelected: state.enabled
                    ? (_) => context.read<EqualizerCubit>().applyPreset(preset)
                    : null,
              );
            }),
            if (state.selectedPreset == 'Custom' ||
                (!EqualizerCubit.presets.containsKey(state.selectedPreset) &&
                    !state.customPresets.containsKey(state.selectedPreset)))
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(
                  l10n.tr('custom'),
                  style: const TextStyle(fontSize: 12.5),
                ),
                selected: true,
                onSelected: null,
              ),
          ],
        ),

        const SizedBox(height: AppSpacing.md),

        // Frequency Bands
        Text(
          AppLocalizations.of(context).tr('frequencyBands'),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: AppSpacing.sm),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 220),
          opacity: state.enabled ? 1.0 : 0.48,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: ThemeColors.surfaceColor(context),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: ThemeColors.borderColor(context)),
            ),
            child: SizedBox(
              height: (MediaQuery.sizeOf(context).height * 0.28).clamp(
                156.0,
                224.0,
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Center(
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: ThemeColors.borderColor(context),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: state.bands.map((band) {
                      final freqLabel = _formatFrequency(
                        band.centerFrequencyHz,
                      );
                      return Expanded(
                        child: Semantics(
                          label: freqLabel,
                          value:
                              '${band.gain >= 0 ? '+' : ''}${band.gain.toStringAsFixed(1)} dB',
                          child: GestureDetector(
                            onDoubleTap: state.enabled
                                ? () {
                                    HapticFeedback.selectionClick();
                                    context.read<EqualizerCubit>().setBandGain(
                                      band.index,
                                      0.0,
                                    );
                                  }
                                : null,
                            child: Column(
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    '${band.gain >= 0 ? '+' : ''}${band.gain.toStringAsFixed(1)} dB',
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: ThemeColors.iconColor(context),
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: RotatedBox(
                                    quarterTurns: 3,
                                    child: Slider(
                                      value: band.gain,
                                      min: band.minDecibels,
                                      max: band.maxDecibels,
                                      onChanged: state.enabled
                                          ? (value) => context
                                                .read<EqualizerCubit>()
                                                .setBandGain(band.index, value)
                                          : null,
                                    ),
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    freqLabel,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          l10n.tr('equalizerIdleHint'),
          style: TextStyle(
            fontSize: AppSizing.caption,
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}
