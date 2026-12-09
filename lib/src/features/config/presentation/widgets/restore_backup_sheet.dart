import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/native_file_picker.dart';
import 'package:meloplay/src/core/services/storage/backup_service.dart';
import 'package:meloplay/src/features/config/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/config/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';

/// Bottom sheet form for restoring playlists, favorites, and settings from JSON.
class RestoreBackupSheetContent extends StatefulWidget {
  const RestoreBackupSheetContent({super.key, required this.parentContext});

  final BuildContext parentContext;

  @override
  State<RestoreBackupSheetContent> createState() =>
      _RestoreBackupSheetContentState();
}

class _RestoreBackupSheetContentState extends State<RestoreBackupSheetContent> {
  final TextEditingController _controller = TextEditingController();
  bool _isLoading = false;
  bool _isPreviewLoading = false;
  int _previewGeneration = 0;
  BackupRestoreMode _mode = BackupRestoreMode.merge;
  BackupRestorePreview? _preview;

  BackupService get _backupService =>
      sl.isRegistered<BackupService>() ? sl<BackupService>() : BackupService();

  @override
  void dispose() {
    _previewGeneration++;
    _controller.dispose();
    super.dispose();
  }

  Future<void> _updatePreview() async {
    final generation = ++_previewGeneration;
    final input = _controller.text.trim();
    final mode = _mode;
    if (!input.startsWith('{')) {
      if (mounted) {
        setState(() {
          _preview = null;
          _isPreviewLoading = false;
        });
      }
      return;
    }
    if (mounted) {
      setState(() => _isPreviewLoading = true);
    }
    try {
      final preview = await _backupService.previewFromJson(input, mode: mode);
      if (!mounted ||
          generation != _previewGeneration ||
          _controller.text.trim() != input ||
          _mode != mode) {
        return;
      }
      setState(() {
        _preview = preview;
        _isPreviewLoading = false;
      });
    } catch (_) {
      if (!mounted || generation != _previewGeneration) return;
      setState(() {
        _preview = null;
        _isPreviewLoading = false;
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted || text == null || text.isEmpty) return;
    _controller.text = text;
    setState(() {});
    unawaited(_updatePreview());
  }

  Future<void> _browseFile() async {
    try {
      final picked = await NativeFilePicker.pickTextFile();
      if (!mounted || picked == null) return;
      _controller.text = picked.content;
      setState(() {});
      unawaited(_updatePreview());
    } catch (_) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('fileNotFound'),
          isError: true,
        );
      }
    }
  }

  Future<void> _restore() async {
    if (_isLoading || _isPreviewLoading) return;
    final input = _controller.text.trim();
    if (input.isEmpty) return;

    if (_mode == BackupRestoreMode.replace) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.tr('replaceBackup')),
          content: Text(l10n.tr('replaceBackupConfirm')),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.tr('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.tr('restore')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isLoading = true);
    try {
      String rawJson = input;
      if (!input.startsWith('{')) {
        final file = File(input);
        if (!await file.exists()) {
          if (mounted) {
            AppSnackBar.show(
              context,
              AppLocalizations.of(context).tr('fileNotFound'),
              isError: true,
            );
          }
          return;
        }
        final fileLength = await file.length();
        if (fileLength > BackupService.maxBackupBytes) {
          throw const FormatException(
            'Backup file exceeds maximum supported size',
          );
        }
        rawJson = await file.readAsString();
      }

      final summary = await _backupService.restoreFromJson(
        rawJson,
        mode: _mode,
      );
      if (!mounted) return;

      final parent = widget.parentContext;
      if (parent.mounted) {
        await parent.read<PlaylistsCubit>().queryPlaylists();
        if (parent.mounted) {
          parent.read<FavoritesBloc>().add(FetchFavorites());
          try {
            parent.read<ThemeBloc>().add(ReloadTheme());
          } catch (_) {}
          try {
            parent.read<LocaleCubit>().reload();
          } catch (_) {}
          try {
            unawaited(parent.read<EqualizerCubit>().loadEqualizer());
          } catch (_) {}
          try {
            final homeBloc = parent.read<HomeBloc>();
            homeBloc.add(GetSongsEvent());
            homeBloc.add(GetAlbumsEvent(forceRefresh: true));
            homeBloc.add(GetArtistsEvent(forceRefresh: true));
            homeBloc.add(GetGenresEvent(forceRefresh: true));
          } catch (_) {}
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      if (parent.mounted) {
        AppSnackBar.show(
          parent,
          AppLocalizations.of(parent).tr('restoredBackupSummary', {
            'playlists': summary.playlistsCount,
            'favorites': summary.favoritesCount,
          }),
        );
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.show(
          context,
          '${AppLocalizations.of(context).tr('invalidBackup')}: $e',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final input = _controller.text.trim();
    final isJsonInput = input.startsWith('{');
    final hasValidPreview = !isJsonInput || _preview != null;
    final canRestore =
        !_isLoading &&
        !_isPreviewLoading &&
        input.isNotEmpty &&
        hasValidPreview;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          onChanged: (_) {
            setState(() {});
            unawaited(_updatePreview());
          },
          maxLines: 5,
          minLines: 3,
          decoration: InputDecoration(
            hintText: l10n.tr('restoreBackupHint'),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            suffixIcon: IconButton(
              icon: const Icon(Icons.content_paste_rounded, size: 20),
              tooltip: l10n.tr('paste'),
              onPressed: _isLoading ? null : _pasteFromClipboard,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SegmentedButton<BackupRestoreMode>(
          segments: [
            ButtonSegment<BackupRestoreMode>(
              value: BackupRestoreMode.merge,
              label: Text(l10n.tr('mergeBackup')),
              icon: const Icon(Icons.merge_rounded, size: 16),
            ),
            ButtonSegment<BackupRestoreMode>(
              value: BackupRestoreMode.replace,
              label: Text(l10n.tr('replaceBackup')),
              icon: const Icon(Icons.sync_alt_rounded, size: 16),
            ),
          ],
          selected: {_mode},
          onSelectionChanged: _isLoading
              ? null
              : (selection) {
                  setState(() => _mode = selection.first);
                  unawaited(_updatePreview());
                },
        ),
        if (_preview != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              l10n.tr('backupPreviewSummary', {
                'playlists': _preview!.playlistsToImport,
                'favorites': _preview!.matchedFavoritesCount,
                'unmatched': _preview!.totalUnmatchedCount,
              }),
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _isLoading ? null : _browseFile,
          icon: const Icon(Icons.folder_open_rounded, size: 18),
          label: Text(l10n.tr('browseFile')),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: canRestore ? _restore : null,
          icon: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.restore_rounded),
          label: Text(l10n.tr('restore')),
        ),
      ],
    );
  }
}
