import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/features/playlists/data/m3u_helper.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/platform/native_file_picker.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';

/// Bottom sheet form for importing a `.m3u` playlist from file path or pasted text.
class ImportM3uSheetContent extends StatefulWidget {
  const ImportM3uSheetContent({super.key, required this.parentContext});

  final BuildContext parentContext;

  @override
  State<ImportM3uSheetContent> createState() => _ImportM3uSheetContentState();
}

class _ImportM3uSheetContentState extends State<ImportM3uSheetContent> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _sourceController = TextEditingController();
  bool _initializedDefaultName = false;
  bool _isLoading = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedDefaultName) {
      _initializedDefaultName = true;
      _nameController.text = AppLocalizations.of(context)
          .tr('importedPlaylist');
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _sourceController.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (!mounted || text == null || text.isEmpty) return;
    _sourceController.text = text;
    setState(() {});
  }

  Future<void> _browseFile() async {
    try {
      final picked = await NativeFilePicker.pickTextFile();
      if (!mounted || picked == null) return;
      _sourceController.text = picked.content;
      final defaultName = AppLocalizations.of(context).tr('importedPlaylist');
      final currentName = _nameController.text.trim();
      if ((currentName.isEmpty || currentName == defaultName) &&
          picked.name.isNotEmpty) {
        final base = picked.name.replaceFirst(
          RegExp(r'\.(m3u8?|txt)$', caseSensitive: false),
          '',
        );
        if (base.trim().isNotEmpty) {
          _nameController.text = base.trim();
        }
      }
      setState(() {});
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

  Future<void> _import() async {
    if (_isLoading) return;
    final rawInput = _sourceController.text.trim();
    final playlistName = _nameController.text.trim();
    if (rawInput.isEmpty || playlistName.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      String content = rawInput;
      final lowerInput = rawInput.toLowerCase();
      if (!rawInput.contains('\n') &&
          (lowerInput.endsWith('.m3u') || lowerInput.endsWith('.m3u8'))) {
        final file = File(rawInput);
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
        content = await file.readAsString();
      }

      if (!mounted) return;
      final parent = widget.parentContext;
      if (!parent.mounted) return;

      final paths = M3uHelper.parsePaths(content);
      final librarySongs = parent.read<LibraryBloc>().state.songs;
      final matched = M3uHelper.matchLibrarySongs(paths, librarySongs);

      if (matched.isEmpty) {
        if (mounted) {
          AppSnackBar.show(
            context,
            AppLocalizations.of(context).tr('noMatchingLibrarySongs'),
            isError: true,
          );
        }
        return;
      }

      final db = sl.isRegistered<PlaylistDB>()
          ? sl<PlaylistDB>()
          : PlaylistDB();
      await db.init();
      final id = await db.createPlaylist(playlistName);
      for (final song in matched) {
        await db.addToPlaylist(id, song);
      }

      if (!mounted) return;
      if (parent.mounted) {
        await parent.read<PlaylistsCubit>().queryPlaylists();
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      if (parent.mounted) {
        AppSnackBar.show(
          parent,
          AppLocalizations.of(parent).tr('importedSongsInto', {
            'count': matched.length,
            'name': playlistName,
          }),
        );
      }
    } catch (error, stack) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('importM3uFailed'),
          isError: true,
        );
      }
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: 'ImportM3u'),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canImport =
        !_isLoading &&
        _nameController.text.trim().isNotEmpty &&
        _sourceController.text.trim().isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nameController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: l10n.tr('playlistName'),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _sourceController,
          onChanged: (_) => setState(() {}),
          maxLines: 4,
          minLines: 2,
          decoration: InputDecoration(
            hintText: l10n.tr('importM3uHint'),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
            suffixIcon: IconButton(
              icon: const Icon(Icons.content_paste_rounded, size: 20),
              tooltip: l10n.tr('paste'),
              onPressed: _isLoading ? null : _pasteFromClipboard,
            ),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _isLoading ? null : _browseFile,
          icon: const Icon(Icons.folder_open_rounded, size: 18),
          label: Text(l10n.tr('browseFile')),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: canImport ? _import : null,
          icon: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.file_download_done_rounded),
          label: Text(l10n.tr('importM3u')),
        ),
      ],
    );
  }
}
