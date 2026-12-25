import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/shared/media/presentation/playlist_cover.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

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
        _showFailure();
        return;
      }
      Navigator.of(context).pop();
      AppSnackBar.show(
        context,
        '${AppLocalizations.of(context).tr('addedTo')} "${AppLocalizations.of(context).playlistName(playlist.playlist)}"',
      );
    } catch (_) {
      if (mounted) _showFailure();
    }
  }

  void _showFailure() {
    setState(() => _isSubmitting = false);
    AppSnackBar.show(
      context,
      AppLocalizations.of(context).tr('error'),
      isError: true,
    );
  }

  Future<void> _createAndAdd() async {
    if (_isSubmitting) return;
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<PlaylistsCubit>();
    setState(() => _isSubmitting = true);
    try {
      final name = await showAppTextInputDialog(
        context: context,
        title: l10n.tr('newPlaylist'),
        hintText: l10n.tr('playlistName'),
        confirmLabel: l10n.tr('create'),
      );
      if (!mounted || name == null) return;
      final id = await cubit.createPlaylistWithSongs(name, [widget.song]);
      if (!mounted) return;
      if (id == null) {
        _showFailure();
        return;
      }
      AppSnackBar.show(context, '${l10n.tr('addedTo')} "$name"');
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) _showFailure();
    } finally {
      if (mounted && _isSubmitting) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: AppLoadingView(),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.tonalIcon(
          onPressed: _isSubmitting ? null : _createAndAdd,
          icon: const Icon(Icons.add_rounded, size: AppSizing.size20),
          label: Text(AppLocalizations.of(context).tr('newPlaylist')),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(AppSizing.buttonRegular),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.card),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.smMd),
        if (_playlists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lgSm),
            child: Text(
              AppLocalizations.of(context).tr('noPlaylistsCreateAbove'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppSizing.font13,
                color: colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          )
        else
          Column(
            children: [
              for (final playlist in _playlists)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.smLg,
                      vertical: AppSpacing.xxs,
                    ),
                    leading: PlaylistCoverWidget(
                      coverPath: playlist.coverPath,
                      isSmart: playlist.isSmart,
                      size: AppSizing.size42,
                      borderRadius: AppRadius.artwork,
                    ),
                    title: Text(
                      AppLocalizations.of(context)
                          .playlistName(playlist.playlist),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${playlist.numOfSongs} ${AppLocalizations.of(context).tr(playlist.numOfSongs == 1 ? 'songSingular' : 'songPlural')}',
                      style: TextStyle(
                        fontSize: AppSizing.font12,
                        color: colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    onTap: _isSubmitting
                        ? null
                        : () => _addToPlaylist(playlist),
                  ),
                ),
            ],
          ),
      ],
    );
  }
}
