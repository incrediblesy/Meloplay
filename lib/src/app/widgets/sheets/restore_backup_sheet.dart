import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/platform/native_file_picker.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/settings/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/shared/presentation/utils/optional_provider.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sheet_actions.dart';

/// Bottom sheet form for restoring playlists, favorites, and settings from JSON.
class RestoreBackupSheetContent extends StatefulWidget {
  const RestoreBackupSheetContent({
    super.key,
    required this.parentContext,
    this.backupService,
  });

  final BuildContext parentContext;
  final BackupService? backupService;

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
  String? _previewError;
  String? _previewJson;
  PickedTextFile? _pickedFile;

  BackupService get _backupService =>
      widget.backupService ?? AppScope.require<BackupService>(context);

  @override
  void dispose() {
    _previewGeneration++;
    _controller.dispose();
    super.dispose();
  }

  Future<void> _updatePreview() async {
    final generation = ++_previewGeneration;
    final input = _controller.text.trim();
    final picked = _pickedFile;
    final mode = _mode;
    setState(() {
      _preview = null;
      _previewError = null;
      _previewJson = null;
      _isPreviewLoading = picked != null || input.isNotEmpty;
    });
    if (!_isPreviewLoading) return;
    try {
      final json =
          picked?.content ??
          (input.startsWith('{') || input.startsWith('[')
              ? input
              : await _readBackupFile(File(input)));
      final preview = await _backupService.previewFromJson(json, mode: mode);
      if (!mounted || generation != _previewGeneration) return;
      setState(() {
        _preview = preview;
        _previewJson = json;
        _isPreviewLoading = false;
      });
    } catch (error) {
      if (!mounted || generation != _previewGeneration) return;
      setState(() {
        _previewError = _errorKey(error);
        _isPreviewLoading = false;
      });
    }
  }

  Future<String> _readBackupFile(File file) async {
    final opened = await file.open();
    try {
      final length = await opened.length();
      if (length > BackupService.maxBackupBytes) {
        throw const BackupTooLarge();
      }
      final bytes = await opened.read(length + 1);
      if (bytes.length != length) {
        throw const FormatException('Backup changed while reading');
      }
      return utf8.decode(bytes);
    } finally {
      await opened.close();
    }
  }

  String _errorKey(Object error) => switch (error) {
    UnsupportedBackupVersion() => 'unsupportedBackupVersion',
    BackupTooLarge() => 'backupTooLarge',
    PlatformException(code: 'FILE_TOO_LARGE') => 'backupTooLarge',
    FileSystemException() => 'fileNotFound',
    _ => 'invalidBackup',
  };

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted || text == null || text.isEmpty) return;
    _pickedFile = null;
    _controller.text = text;
    setState(() {});
    unawaited(_updatePreview());
  }

  Future<void> _browseFile() async {
    try {
      final picked = await NativeFilePicker.pickTextFile(
        maxBytes: BackupService.maxBackupBytes,
      );
      if (!mounted || picked == null) return;
      _pickedFile = picked;
      _controller.text = picked.name;
      unawaited(_updatePreview());
    } catch (error) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr(_errorKey(error)),
          isError: true,
        );
      }
    }
  }

  Future<void> _restore() async {
    if (_isLoading || _isPreviewLoading) return;
    final json = _previewJson;
    if (json == null) return;
    final mode = _mode;
    setState(() => _isLoading = true);

    try {
      if (mode == BackupRestoreMode.replace) {
        final l10n = AppLocalizations.of(context);
        final confirmed = await showAppConfirmDialog(
          context: context,
          title: l10n.tr('replaceBackup'),
          message: l10n.tr('replaceBackupConfirm'),
          confirmLabel: l10n.tr('restore'),
          isDestructive: true,
        );
        if (confirmed != true || !mounted) return;
      }

      final summary = await _backupService.restoreFromJson(json, mode: mode);
      if (!mounted) return;

      final parent = widget.parentContext;
      if (parent.mounted) {
        await parent.read<PlaylistsCubit>().queryPlaylists();
        if (parent.mounted) {
          parent.read<FavoritesBloc>().add(FetchFavorites());
          maybeRead<ThemeBloc>(parent)?.add(ReloadTheme());
          maybeRead<LocaleCubit>(parent)?.reload();
          final equalizer = maybeRead<EqualizerCubit>(parent);
          if (equalizer != null) unawaited(equalizer.loadEqualizer());
          maybeRead<LibraryBloc>(parent)
            ?..add(GetSongsEvent())
            ..add(GetAlbumsEvent(forceRefresh: true))
            ..add(GetArtistsEvent(forceRefresh: true))
            ..add(GetGenresEvent(forceRefresh: true));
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
          AppLocalizations.of(context).tr(_errorKey(e)),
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
    final canRestore =
        !_isLoading && !_isPreviewLoading && _previewJson != null;
    final previewError = _previewError;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: _isLoading ? null : _browseFile,
          icon: const Icon(Icons.folder_open_rounded, size: AppSizing.size18),
          label: Text(l10n.tr('browseFile')),
        ),
        const SizedBox(height: AppSpacing.smLg),
        TextField(
          controller: _controller,
          enabled: !_isLoading,
          onChanged: (_) {
            _pickedFile = null;
            unawaited(_updatePreview());
          },
          maxLines: 5,
          minLines: 3,
          decoration: InputDecoration(
            hintText: l10n.tr('restoreBackupHint'),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            suffixIcon: IconButton(
              icon: const Icon(
                Icons.content_paste_rounded,
                size: AppSizing.size20,
              ),
              tooltip: l10n.tr('paste'),
              onPressed: _isLoading ? null : _pasteFromClipboard,
            ),
          ),
        ),
        if (previewError != null)
          Text(
            l10n.tr(previewError),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: AppSpacing.smLg),
        SegmentedButton<BackupRestoreMode>(
          segments: [
            ButtonSegment<BackupRestoreMode>(
              value: BackupRestoreMode.merge,
              label: Text(l10n.tr('mergeBackup')),
              icon: const Icon(Icons.merge_rounded, size: AppSizing.size16),
            ),
            ButtonSegment<BackupRestoreMode>(
              value: BackupRestoreMode.replace,
              label: Text(l10n.tr('replaceBackup')),
              icon: const Icon(Icons.sync_alt_rounded, size: AppSizing.size16),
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
        if (_isPreviewLoading) const LinearProgressIndicator(),
        if (_preview != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.smMd,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Text(
              l10n.tr('backupPreviewSummary', {
                'playlists': _preview!.playlistsToImport,
                'favorites': _preview!.matchedFavoritesCount,
                'unmatched': _preview!.totalUnmatchedCount,
              }),
              style: TextStyle(
                fontSize: AppSizing.font12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.smLg),
        AppSheetActions(
          primaryLabel: l10n.tr('restore'),
          primaryIcon: Icons.restore_rounded,
          onPrimary: canRestore ? _restore : null,
          isLoading: _isLoading,
        ),
      ],
    );
  }
}
