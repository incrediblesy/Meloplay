import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/library/bloc/scan/scan_cubit.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/features/library/presentation/folders/folders_view.dart';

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
    if (!sl.isRegistered<LibraryRepository>()) {
      if (mounted) setState(() => _loadingFolders = false);
      return;
    }
    try {
      final songs = await sl<LibraryRepository>().getAllSongsUnfiltered();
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
    setState(() => _durationValue = value);
    await context.read<ScanCubit>().setDuration(value);
    if (!mounted) return;
    _refreshLibrary();
  }

  Future<void> _setSize(int value) async {
    setState(() => _sizeValue = value);
    await context.read<ScanCubit>().setSize(value);
    if (!mounted) return;
    _refreshLibrary();
  }

  Future<void> _toggleFolder(String folderPath) async {
    setState(() {
      if (_excludedFolders.contains(folderPath)) {
        _excludedFolders.remove(folderPath);
      } else {
        _excludedFolders.add(folderPath);
      }
    });
    await context.read<ScanCubit>().toggleFolderExcluded(folderPath);
    if (!mounted) return;
    _refreshLibrary();
  }

  Future<void> _scanLibrary() async {
    setState(() => _isScanning = true);
    final homeBloc = context.read<LibraryBloc>();
    _refreshLibrary();
    await homeBloc.stream
        .firstWhere((s) => !s.isLoading)
        .timeout(const Duration(seconds: 5), onTimeout: () => homeBloc.state);
    await _loadFolders();
    if (!mounted) return;
    setState(() => _isScanning = false);
    AppSnackBar.show(
      context,
      AppLocalizations.of(context).tr('libraryRescanned'),
    );
  }

  Future<void> _resetDefaults() async {
    setState(() {
      _durationValue = 0;
      _sizeValue = 0;
      _excludedFolders.clear();
    });
    final cubit = context.read<ScanCubit>();
    await Future.wait([
      cubit.setDuration(0),
      cubit.setSize(0),
      cubit.clearExcludedFolders(),
    ]);
    if (!mounted) return;
    _refreshLibrary();
    AppSnackBar.show(context, AppLocalizations.of(context).tr('filtersReset'));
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
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          if (!_loadingFolders && _folders.isNotEmpty) ...[
            Builder(
              builder: (context) {
                var totalTracks = 0;
                var includedTracks = 0;
                for (final f in _folders) {
                  final folderExcluded = _excludedFolders.contains(f.path);
                  for (final s in f.songs) {
                    totalTracks++;
                    final passesDuration =
                        (s.duration ?? 0) >= _durationValue * 1000;
                    final passesSize = s.size >= _sizeValue * 1024;
                    if (!folderExcluded && passesDuration && passesSize) {
                      includedTracks++;
                    }
                  }
                }
                final excludedTracks = totalTracks - includedTracks;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: ThemeColors.cardSurface(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ThemeColors.borderColor(context),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.library_music_outlined,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.tr('scanTrackCounts', {
                              'included': includedTracks,
                              'excluded': excludedTracks,
                            }),
                            style: TextStyle(
                              fontSize: 13,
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
          _FilterSection(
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
          const SizedBox(height: 20),
          _FilterSection(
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
          const SizedBox(height: 20),
          _ExcludedFoldersSection(
            folders: _folders,
            excludedFolders: _excludedFolders,
            isLoading: _loadingFolders,
            onToggle: (path) => unawaited(_toggleFolder(path)),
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
            label: Text(
              _isScanning
                  ? l10n.tr('scanningLibrary')
                  : l10n.tr('rescanLibrary'),
            ),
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

class _ExcludedFoldersSection extends StatefulWidget {
  const _ExcludedFoldersSection({
    required this.folders,
    required this.excludedFolders,
    required this.isLoading,
    required this.onToggle,
  });

  final List<FolderGroup> folders;
  final Set<String> excludedFolders;
  final bool isLoading;
  final ValueChanged<String> onToggle;

  @override
  State<_ExcludedFoldersSection> createState() =>
      _ExcludedFoldersSectionState();
}

class _ExcludedFoldersSectionState extends State<_ExcludedFoldersSection> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  static String _formatFolderPath(String rawPath, AppLocalizations l10n) {
    final normalized = rawPath.replaceAll('\\', '/');
    final stripped = normalized.replaceFirst(
      RegExp(r'^/storage/(?:emulated/\d+|[^/]+)/?'),
      '',
    );
    return stripped.isEmpty ? l10n.tr('internalStorage') : stripped;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final folders = widget.folders;
    final excludedFolders = widget.excludedFolders;
    final isLoading = widget.isLoading;
    final visibleFolders = _query.isEmpty
        ? folders
        : folders
              .where(
                (f) =>
                    f.name.toLowerCase().contains(_query) ||
                    f.path.toLowerCase().contains(_query),
              )
              .toList();

    return Material(
      color: ThemeColors.cardSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        side: BorderSide(color: ThemeColors.borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.tr('excludedFolders'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ),
                if (excludedFolders.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.error.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${excludedFolders.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.error,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              l10n.tr('excludedFoldersSub'),
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 12),
            if (isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else if (folders.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  l10n.tr('noFoldersFound'),
                  style: TextStyle(
                    fontSize: 13,
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              )
            else ...[
              if (folders.length > 6) ...[
                TextField(
                  controller: _searchController,
                  onChanged: (v) =>
                      setState(() => _query = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: l10n.tr('searchFoldersHint'),
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Column(
                children: visibleFolders.map((folder) {
                  final isExcluded = excludedFolders.contains(folder.path);
                  final countLabel =
                      '${folder.songs.length} ${l10n.tr(folder.songs.length == 1 ? 'songSingular' : 'songPlural')}';
                  return SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      folder.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isExcluded
                            ? colorScheme.onSurface.withValues(alpha: 0.5)
                            : colorScheme.onSurface,
                        decoration: isExcluded
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                    ),
                    subtitle: Text(
                      '$countLabel • ${_formatFolderPath(folder.path, l10n)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                    activeTrackColor: colorScheme.error,
                    value: isExcluded,
                    onChanged: (_) => widget.onToggle(folder.path),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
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
    this.customLabel,
    this.onCustomTap,
  });

  final String title;
  final String subtitle;
  final Map<int, String> options;
  final int selectedValue;
  final ValueChanged<int> onSelected;
  final String? customLabel;
  final VoidCallback? onCustomTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isCustomSelected = !options.containsKey(selectedValue);

    return Material(
      color: ThemeColors.cardSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        side: BorderSide(color: ThemeColors.borderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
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
              children: [
                ...options.entries.map((entry) {
                  final selected = entry.key == selectedValue;
                  return ChoiceChip(
                    label: Text(entry.value),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: colorScheme.primary,
                    backgroundColor: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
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
                }),
                if (customLabel != null && onCustomTap != null)
                  ChoiceChip(
                    avatar: Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: isCustomSelected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    label: Text(customLabel!),
                    selected: isCustomSelected,
                    showCheckmark: false,
                    selectedColor: colorScheme.primary,
                    backgroundColor: colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.45),
                    side: BorderSide.none,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isCustomSelected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    onSelected: (_) => onCustomTap!(),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
