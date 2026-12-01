import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/helpers/m3u_helper.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/playlist_db.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/core/media/media_library.dart';

/// Bottom sheet form for importing a `.m3u` playlist from file path or pasted text.
class ImportM3uSheetContent extends StatefulWidget {
  const ImportM3uSheetContent({super.key, required this.parentContext});

  final BuildContext parentContext;

  @override
  State<ImportM3uSheetContent> createState() => _ImportM3uSheetContentState();
}

class _ImportM3uSheetContentState extends State<ImportM3uSheetContent> {
  final TextEditingController _nameController = TextEditingController(
    text: 'Imported Playlist',
  );
  final TextEditingController _sourceController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _sourceController.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final rawInput = _sourceController.text.trim();
    final playlistName = _nameController.text.trim();
    if (rawInput.isEmpty || playlistName.isEmpty) return;

    String content = rawInput;
    if (!rawInput.contains('\n') && rawInput.toLowerCase().endsWith('.m3u')) {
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
    final librarySongs = parent.read<HomeBloc>().state.songs;
    final byFullPath = <String, SongModel>{
      for (final s in librarySongs) s.data: s,
    };
    final byFileName = <String, SongModel>{
      for (final s in librarySongs)
        s.data.split(RegExp(r'[/\\]')).last.toLowerCase(): s,
    };

    final matched = <SongModel>[];
    for (final path in paths) {
      final exact = byFullPath[path];
      if (exact != null) {
        matched.add(exact);
        continue;
      }
      final fileName = path.split(RegExp(r'[/\\]')).last.toLowerCase();
      final fallback = byFileName[fileName];
      if (fallback != null) {
        matched.add(fallback);
      }
    }

    if (matched.isEmpty) {
      if (mounted) {
        AppSnackBar.show(
          context,
          'No matching library songs found',
          isError: true,
        );
      }
      return;
    }

    final db = PlaylistDB();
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
        'Imported ${matched.length} ${matched.length == 1 ? 'song' : 'songs'} into "$playlistName"',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: AppLocalizations.of(context).tr('playlistName'),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _sourceController,
          maxLines: 4,
          minLines: 2,
          decoration: InputDecoration(
            hintText: '/storage/emulated/0/Music/list.m3u or #EXTM3U...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _import,
          icon: const Icon(Icons.file_download_done_rounded),
          label: Text(AppLocalizations.of(context).tr('importM3u')),
        ),
      ],
    );
  }
}
