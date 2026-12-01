import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/features/config/bloc/scan/scan_cubit.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  static const Map<int, String> _durationOptions = {
    0: 'None',
    15: '15 sec',
    30: '30 sec',
    60: '1 min',
    120: '2 min',
    300: '5 min',
  };

  static const Map<int, String> _sizeOptions = {
    0: 'None',
    50: '50 KB',
    100: '100 KB',
    200: '200 KB',
    500: '500 KB',
    1024: '1 MB',
  };

  late int _durationValue;
  late int _sizeValue;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<ScanCubit>();
    _durationValue = cubit.minDurationSec;
    _sizeValue = cubit.minSizeKb;
  }

  Future<void> _scanLibrary() async {
    setState(() => _isScanning = true);
    context.read<HomeBloc>().add(GetSongsEvent());
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    setState(() => _isScanning = false);
    AppSnackBar.show(
      context,
      AppLocalizations.of(context).tr('libraryRescanned'),
    );
  }

  void _resetDefaults() {
    setState(() {
      _durationValue = 0;
      _sizeValue = 0;
    });
    final cubit = context.read<ScanCubit>();
    cubit.setDuration(0);
    cubit.setSize(0);
    context.read<HomeBloc>().add(GetSongsEvent());
    AppSnackBar.show(
      context,
      AppLocalizations.of(context).tr('filtersReset'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return ThemedScaffold(
      title: l10n.tr('scanAndFilters'),
      actions: [
        TextButton(onPressed: _resetDefaults, child: Text(l10n.tr('reset'))),
      ],
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _FilterSection(
            title: l10n.tr('minDuration'),
            subtitle: l10n.tr('minDurationSub'),
            options: _durationOptions,
            selectedValue: _durationValue,
            onSelected: (value) {
              setState(() => _durationValue = value);
              context.read<ScanCubit>().setDuration(value);
            },
          ),
          const SizedBox(height: 20),
          _FilterSection(
            title: l10n.tr('minFileSize'),
            subtitle: l10n.tr('minFileSizeSub'),
            options: _sizeOptions,
            selectedValue: _sizeValue,
            onSelected: (value) {
              setState(() => _sizeValue = value);
              context.read<ScanCubit>().setSize(value);
            },
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: _isScanning ? null : _scanLibrary,
            icon: _isScanning
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.onPrimary,
                    ),
                  )
                : const Icon(Icons.radar_rounded, size: 20),
            label: Text(_isScanning ? 'Scanning Library...' : 'Rescan Library'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterSection extends StatelessWidget {
  const _FilterSection({
    required this.title,
    required this.subtitle,
    required this.options,
    required this.selectedValue,
    required this.onSelected,
  });

  final String title;
  final String subtitle;
  final Map<int, String> options;
  final int selectedValue;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.05)
            : Colors.black.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(
            alpha: isDark ? 0.18 : 0.35,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              color: colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.entries.map((entry) {
              final selected = entry.key == selectedValue;
              return ChoiceChip(
                label: Text(entry.value),
                selected: selected,
                showCheckmark: false,
                selectedColor: colorScheme.primary,
                backgroundColor: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                labelStyle: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurface,
                ),
                onSelected: (_) => onSelected(entry.key),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
