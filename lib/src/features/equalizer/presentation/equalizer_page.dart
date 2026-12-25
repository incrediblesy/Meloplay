import 'dart:async';

import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

String equalizerPresetLabel(AppLocalizations l10n, String preset) {
  final key = switch (preset) {
    'Flat' => 'eqPresetFlat',
    'Bass Boost' => 'eqPresetBassBoost',
    'Rock' => 'eqPresetRock',
    'Pop' => 'eqPresetPop',
    'Jazz' => 'eqPresetJazz',
    'Classical' => 'eqPresetClassical',
    'Electronic' => 'eqPresetElectronic',
    _ => null,
  };
  return key == null ? preset : l10n.tr(key);
}

class EqualizerPage extends StatefulWidget {
  const EqualizerPage({super.key});

  @override
  State<EqualizerPage> createState() => _EqualizerPageState();
}

class _EqualizerPageState extends State<EqualizerPage> {
  bool _resetting = false;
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
      listenWhen: (previous, current) =>
          current.status == EqualizerStatus.error &&
          previous.status != EqualizerStatus.error,
      listener: (context, state) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('equalizerError'),
          isError: true,
        );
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
                onPressed: state.enabled && !isFlat && !_resetting
                    ? () async {
                        final l10n = AppLocalizations.of(context);
                        final cubit = context.read<EqualizerCubit>();
                        unawaited(HapticFeedback.selectionClick());
                        setState(() => _resetting = true);
                        try {
                          await cubit.reset();
                          if (mounted) {
                            AppSnackBar.show(
                              this.context,
                              l10n.tr('equalizerReset'),
                            );
                          }
                        } catch (error, stack) {
                          unawaited(
                            ErrorLogger.instance.recordError(
                              error,
                              stack,
                              context: 'EqualizerReset',
                            ),
                          );
                          if (mounted) {
                            AppSnackBar.show(
                              this.context,
                              l10n.tr('error'),
                              isError: true,
                            );
                          }
                        } finally {
                          if (mounted) setState(() => _resetting = false);
                        }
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
      return const AppLoadingView();
    }

    if (state.status == EqualizerStatus.unsupported ||
        (state.status == EqualizerStatus.error && state.bands.isEmpty)) {
      final l10n = AppLocalizations.of(context);
      return EmptyStateView(
        icon: Icons.equalizer_rounded,
        title: l10n.tr('equalizerUnavailable'),
        subtitle: l10n.tr('equalizerUnavailableSub'),
        action: FilledButton.tonalIcon(
          onPressed: () => context.read<EqualizerCubit>().loadEqualizer(),
          icon: const Icon(Icons.refresh_rounded),
          label: Text(l10n.tr('retry')),
        ),
      );
    }

    final l10n = AppLocalizations.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.viewTop,
        AppSpacing.md,
        AppSpacing.md,
      ),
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
              style: const TextStyle(
                fontSize: AppSizing.font14,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              state.enabled ? l10n.tr('active') : l10n.tr('bypassed'),
              style: TextStyle(
                fontSize: AppSizing.font12,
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

        if (state.bands.length >= 2) ...[
          _EqResponseCurveCard(
            gains: state.bands.map((b) => b.gain).toList(),
            minDb: state.bands.first.minDecibels,
            maxDb: state.bands.first.maxDecibels,
            enabled: state.enabled,
            caption: l10n.tr('eqApproxResponse'),
          ),
          const SizedBox(height: AppSpacing.md),
        ],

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
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.smLg,
                  ),
                ),
                onPressed: _promptSavePreset,
                icon: const Icon(
                  Icons.bookmark_add_outlined,
                  size: AppSizing.size17,
                ),
                label: Text(l10n.tr('savePreset')),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xsSm,
          runSpacing: AppSpacing.xsSm,
          children: [
            ...EqualizerCubit.presets.keys.map((preset) {
              final isSelected = state.selectedPreset == preset;
              return ChoiceChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(
                  equalizerPresetLabel(l10n, preset),
                  style: const TextStyle(fontSize: AppSizing.font12),
                ),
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
                label: Text(
                  preset,
                  style: const TextStyle(fontSize: AppSizing.font12),
                ),
                selected: isSelected,
                deleteIcon: const Icon(
                  Icons.close_rounded,
                  size: AppSizing.size15,
                ),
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
                  style: const TextStyle(fontSize: AppSizing.font12),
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
          duration: AppMotion.resolve(
            context,
            const Duration(milliseconds: 220),
          ),
          opacity: state.enabled ? 1.0 : 0.48,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.smMd,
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
                          height: AppSizing.strokeThin,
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
                                    unawaited(HapticFeedback.selectionClick());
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
                                      fontSize: AppSizing.font11,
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
                                      fontSize: AppSizing.font12,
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

class _EqResponseCurveCard extends StatelessWidget {
  const _EqResponseCurveCard({
    required this.gains,
    required this.minDb,
    required this.maxDb,
    required this.enabled,
    required this.caption,
  });

  final List<double> gains;
  final double minDb;
  final double maxDb;
  final bool enabled;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      color: ThemeColors.surfaceColor(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: ThemeColors.borderColor(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.smMd,
          AppSpacing.smLg,
          AppSpacing.smMd,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RepaintBoundary(
              child: SizedBox(
                height: AppSizing.size76,
                width: double.infinity,
                child: CustomPaint(
                  painter: _EqResponseCurvePainter(
                    gains: gains,
                    minDb: minDb,
                    maxDb: maxDb,
                    lineColor: enabled
                        ? colorScheme.primary
                        : colorScheme.onSurface.withValues(alpha: 0.35),
                    gridColor: colorScheme.onSurface.withValues(alpha: 0.14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              caption,
              style: TextStyle(
                fontSize: AppSizing.font11,
                color: colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EqResponseCurvePainter extends CustomPainter {
  _EqResponseCurvePainter({
    required this.gains,
    required this.minDb,
    required this.maxDb,
    required this.lineColor,
    required this.gridColor,
  });

  final List<double> gains;
  final double minDb;
  final double maxDb;
  final Color lineColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (gains.length < 2 || size.width <= 0 || size.height <= 0) return;

    final span = (maxDb - minDb).abs() < 0.01 ? 1.0 : (maxDb - minDb);
    final midY = size.height / 2;

    // 0 dB reference line
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, midY), Offset(size.width, midY), gridPaint);

    final points = <Offset>[];
    for (var i = 0; i < gains.length; i++) {
      final x = size.width * (i / (gains.length - 1));
      final norm = ((gains[i] - minDb) / span).clamp(0.0, 1.0);
      final y = size.height - (norm * (size.height - 16) + 8);
      points.add(Offset(x, y));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final cpX = (p0.dx + p1.dx) / 2;
      path.cubicTo(cpX, p0.dy, cpX, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, midY)
      ..lineTo(points.first.dx, midY)
      ..close();

    final fillPaint = Paint()
      ..color = lineColor.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);

    final dotPaint = Paint()..color = lineColor;
    for (final pt in points) {
      canvas.drawCircle(pt, 3.5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _EqResponseCurvePainter oldDelegate) {
    if (oldDelegate.lineColor != lineColor ||
        oldDelegate.minDb != minDb ||
        oldDelegate.maxDb != maxDb ||
        oldDelegate.gains.length != gains.length) {
      return true;
    }
    for (var i = 0; i < gains.length; i++) {
      if ((oldDelegate.gains[i] - gains[i]).abs() > 0.01) return true;
    }
    return false;
  }
}
