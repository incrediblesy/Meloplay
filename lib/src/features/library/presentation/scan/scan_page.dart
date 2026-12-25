import 'dart:async';

import 'package:meloplay/src/core/diagnostics/error_logger.dart';

import 'package:meloplay/src/features/library/presentation/scan/scan_sections.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/library/bloc/scan/scan_cubit.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/data/library_catalog.dart';
import 'package:meloplay/src/features/library/presentation/folders/folders_view.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  Map<int, String> _durationOptions(AppLocalizations l10n) => {
    0: l10n.tr('none'),
    15: '15 ${l10n.tr('unitSec')}',
    30: '30 ${l10n.tr('unitSec')}',
    60: '1 ${l10n.tr('unitMin')}',
    120: '2 ${l10n.tr('unitMin')}',
    300: '5 ${l10n.tr('unitMin')}',
  };

  Map<int, String> _sizeOptions(AppLocalizations l10n) => {
    0: l10n.tr('none'),
    50: '50 KB',
    100: '100 KB',
    200: '200 KB',
    500: '500 KB',
    1024: '1 MB',
  };

  bool get _hasActiveFilters =>
      _durationValue > 0 || _sizeValue > 0 || _excludedFolders.isNotEmpty;

  late int _durationValue;
  late int _sizeValue;
  late Set<String> _excludedFolders;
  List<FolderGroup> _folders = const [];
  bool _loadingFolders = true;
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<ScanCubit>();
    _durationValue = cubit.minDurationSec;
    _sizeValue = cubit.minSizeKb;
    _excludedFolders = cubit.excludedFolders.toSet();
    unawaited(_loadFolders());
  }

  Future<void> _loadFolders() async {
    if (AppScope.maybe<LibraryCatalog>(context) == null) {
      if (mounted) setState(() => _loadingFolders = false);
      return;
    }
    try {
      final songs = await AppScope.require<LibraryCatalog>(context)
          .getAllSongsUnfiltered();
      final folders = groupSongsByFolder(songs);
      if (!mounted) return;
      setState(() {
        _folders = folders;
        _loadingFolders = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingFolders = false);
    }
  }

  void _refreshLibrary() {
    final homeBloc = context.read<LibraryBloc>();
    homeBloc.add(GetSongsEvent());
    homeBloc.add(GetAlbumsEvent(forceRefresh: true));
    homeBloc.add(GetArtistsEvent(forceRefresh: true));
    homeBloc.add(GetGenresEvent(forceRefresh: true));
  }

  Future<void> _setDuration(int value) async {
    final previous = _durationValue;
    setState(() => _durationValue = value);
    try {
      await context.read<ScanCubit>().setDuration(value);
      if (!mounted) return;
      _refreshLibrary();
    } catch (error, stack) {
      if (mounted) setState(() => _durationValue = previous);
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: 'ScanDuration'),
      );
    }
  }

  Future<void> _setSize(int value) async {
    final previous = _sizeValue;
    setState(() => _sizeValue = value);
    try {
      await context.read<ScanCubit>().setSize(value);
      if (!mounted) return;
      _refreshLibrary();
    } catch (error, stack) {
      if (mounted) setState(() => _sizeValue = previous);
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: 'ScanSize'),
      );
    }
  }

  Future<void> _toggleFolder(String folderPath) async {
    final wasExcluded = _excludedFolders.contains(folderPath);
    setState(() {
      if (wasExcluded) {
        _excludedFolders.remove(folderPath);
      } else {
        _excludedFolders.add(folderPath);
      }
    });
    try {
      await context.read<ScanCubit>().toggleFolderExcluded(folderPath);
      if (!mounted) return;
      _refreshLibrary();
    } catch (error, stack) {
      if (mounted) {
        setState(() {
          if (wasExcluded) {
            _excludedFolders.add(folderPath);
          } else {
            _excludedFolders.remove(folderPath);
          }
        });
      }
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'ScanExcludedFolder',
        ),
      );
    }
  }

  /// Counts tracks included after the current duration, size, and folder
  /// filters. Shared by the summary card and the post-scan result message so
  /// reported numbers always match what the library actually shows.
  ({int included, int excluded}) _trackCounts() {
    var total = 0;
    var included = 0;
    for (final folder in _folders) {
      final folderExcluded = _excludedFolders.contains(folder.path);
      for (final song in folder.songs) {
        total++;
        final passesDuration = (song.duration ?? 0) >= _durationValue * 1000;
        final passesSize = song.size >= _sizeValue * 1024;
        if (!folderExcluded && passesDuration && passesSize) {
          included++;
        }
      }
    }
    return (included: included, excluded: total - included);
  }

  Future<void> _scanLibrary() async {
    setState(() => _isScanning = true);
    final homeBloc = context.read<LibraryBloc>();
    _refreshLibrary();
    var settled = true;
    try {
      await homeBloc.stream
          .firstWhere((s) => !s.isLoading)
          .timeout(const Duration(seconds: 5));
    } catch (_) {
      settled = false;
    }
    await _loadFolders();
    if (!mounted) return;
    setState(() => _isScanning = false);
    final l10n = AppLocalizations.of(context);
    if (!settled) {
      AppSnackBar.show(context, l10n.tr('scanStillRunning'));
      return;
    }
    AppSnackBar.show(
      context,
      l10n.tr('scanCompletedSummary', {'count': _trackCounts().included}),
    );
  }

  Future<void> _resetDefaults() async {
    setState(() {
      _durationValue = 0;
      _sizeValue = 0;
      _excludedFolders.clear();
    });
    final cubit = context.read<ScanCubit>();
    try {
      await Future.wait([
        cubit.setDuration(0),
        cubit.setSize(0),
        cubit.clearExcludedFolders(),
      ]);
      if (!mounted) return;
      _refreshLibrary();
      AppSnackBar.show(
        context,
        AppLocalizations.of(context).tr('filtersReset'),
      );
    } catch (error, stack) {
      if (!mounted) return;
      AppSnackBar.show(
        context,
        AppLocalizations.of(context).tr('error'),
        isError: true,
      );
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'ScanResetFilters',
        ),
      );
    }
  }

  Future<void> _promptCustomDuration() async {
    final l10n = AppLocalizations.of(context);
    final raw = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('minDuration'),
      hintText: l10n.tr('customDurationHint'),
      initialValue: _durationValue > 0 ? '$_durationValue' : '',
      keyboardType: TextInputType.number,
    );
    if (raw == null || !mounted) return;
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed < 0) return;
    await _setDuration(parsed.clamp(0, 3600));
  }

  Future<void> _promptCustomSize() async {
    final l10n = AppLocalizations.of(context);
    final raw = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('minFileSize'),
      hintText: l10n.tr('customSizeHint'),
      initialValue: _sizeValue > 0 ? '$_sizeValue' : '',
      keyboardType: TextInputType.number,
    );
    if (raw == null || !mounted) return;
    final parsed = int.tryParse(raw.trim());
    if (parsed == null || parsed < 0) return;
    await _setSize(parsed.clamp(0, 102400));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return ThemedScaffold(
      title: l10n.tr('scanAndFilters'),
      actions: [
        TextButton(
          onPressed: _hasActiveFilters
              ? () => unawaited(_resetDefaults())
              : null,
          child: Text(l10n.tr('reset')),
        ),
      ],
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.viewTop,
          AppSpacing.md,
          AppSpacing.lgXl,
        ),
        children: [
          if (!_loadingFolders && _folders.isNotEmpty) ...[
            Builder(
              builder: (context) {
                final counts = _trackCounts();
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.smMd),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.mdSm,
                      vertical: AppSpacing.smMd,
                    ),
                    decoration: BoxDecoration(
                      color: ThemeColors.surfaceSubtle(context),
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.library_music_outlined,
                          size: AppSizing.size18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: AppSpacing.smLg),
                        Expanded(
                          child: Text(
                            l10n.tr('scanTrackCounts', {
                              'included': counts.included,
                              'excluded': counts.excluded,
                            }),
                            style: TextStyle(
                              fontSize: AppSizing.font13,
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          ScanFilterSection(
            title: l10n.tr('minDuration'),
            subtitle: l10n.tr('minDurationSub'),
            options: _durationOptions(l10n),
            selectedValue: _durationValue,
            onSelected: (value) => unawaited(_setDuration(value)),
            customLabel: _durationOptions(l10n).containsKey(_durationValue)
                ? l10n.tr('custom')
                : '${l10n.tr('custom')} ($_durationValue ${l10n.tr('unitSec')})',
            onCustomTap: () => unawaited(_promptCustomDuration()),
          ),
          const SizedBox(height: AppSpacing.lgSm),
          ScanFilterSection(
            title: l10n.tr('minFileSize'),
            subtitle: l10n.tr('minFileSizeSub'),
            options: _sizeOptions(l10n),
            selectedValue: _sizeValue,
            onSelected: (value) => unawaited(_setSize(value)),
            customLabel: _sizeOptions(l10n).containsKey(_sizeValue)
                ? l10n.tr('custom')
                : '${l10n.tr('custom')} ($_sizeValue KB)',
            onCustomTap: () => unawaited(_promptCustomSize()),
          ),
          const SizedBox(height: AppSpacing.lgSm),
          ExcludedFoldersSection(
            folders: _folders,
            excludedFolders: _excludedFolders,
            isLoading: _loadingFolders,
            onToggle: (path) => unawaited(_toggleFolder(path)),
          ),
          const SizedBox(height: AppSpacing.lgXl),
          FilledButton.icon(
            onPressed: _isScanning ? null : _scanLibrary,
            icon: _isScanning
                ? AppInlineSpinner(
                    size: AppSizing.size18,
                    color: colorScheme.onPrimary,
                  )
                : const Icon(Icons.radar_rounded, size: AppSizing.size20),
            label: Text(
              _isScanning
                  ? l10n.tr('scanningLibrary')
                  : l10n.tr('rescanLibrary'),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(AppSizing.buttonRegular),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.soft),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
