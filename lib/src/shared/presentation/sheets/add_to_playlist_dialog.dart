import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Opens the Add to Playlist bottom sheet using the shared [showAppBottomSheet] chrome.
Future<void> showAddToPlaylistSheet(BuildContext context, SongModel song) {
  return showAppBottomSheet<void>(
    context: context,
    title: AppLocalizations.of(context).tr('addToPlaylist'),
    subtitle: song.title,
    builder: (_) => AddToPlaylistDialog(song: song),
  );
}

class AddToPlaylistDialog extends StatefulWidget {
  const AddToPlaylistDialog({super.key, required this.song});

  final SongModel song;

  @override
  State<AddToPlaylistDialog> createState() => _AddToPlaylistDialogState();
}

class _AddToPlaylistDialogState extends State<AddToPlaylistDialog> {
  List<Playlist> _playlists = [];
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadPlaylists();
  }

  Future<void> _loadPlaylists() async {
    if (!mounted) return;
    try {
      final cubit = context.read<PlaylistsCubit>();
      await cubit.queryPlaylists();
      if (!mounted) return;
      final state = cubit.state;
      setState(() {
        _playlists = state is PlaylistsLoaded ? state.playlists : [];
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  Future<void> _addToPlaylist(Playlist playlist) async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final ok = await context.read<PlaylistsCubit>().addToPlaylist(
        playlist.id,
        widget.song,
      );
      if (!mounted) return;
      if (!ok) {
        setState(() => _isSubmitting = false);
        return;
      }
      Navigator.of(context).pop();
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('addedTo')} "${playlist.playlist}"',
      );
    } catch (_) {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _createAndAdd() async {
    if (_isSubmitting) return;
    final l10n = AppLocalizations.of(context);
    final name = await showAppTextInputDialog(
      context: context,
      title: l10n.tr('newPlaylist'),
      hintText: l10n.tr('playlistName'),
      confirmLabel: l10n.tr('create'),
    );
    if (name == null || !mounted) return;

    final cubit = context.read<PlaylistsCubit>();
    await cubit.createPlaylist(name);
    if (!mounted) return;
    await _loadPlaylists();
    if (!mounted || _playlists.isEmpty) return;

    final created = _playlists.firstWhere(
      (p) => p.playlist == name,
      orElse: () => _playlists.last,
    );
    await _addToPlaylist(created);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.tonalIcon(
          onPressed: _isSubmitting ? null : _createAndAdd,
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(AppLocalizations.of(context).tr('newPlaylist')),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(46),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_playlists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              AppLocalizations.of(context).tr('noPlaylistsCreateAbove'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _playlists.length,
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (context, index) {
                final playlist = _playlists[index];
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 2,
                  ),
                  leading: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.playlist_play_rounded,
                      color: colorScheme.primary,
                    ),
                  ),
                  title: Text(
                    playlist.playlist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${playlist.numOfSongs} ${AppLocalizations.of(context).tr(playlist.numOfSongs == 1 ? 'songSingular' : 'songPlural')}',
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  onTap: _isSubmitting ? null : () => _addToPlaylist(playlist),
                );
              },
            ),
          ),
      ],
    );
  }
}
