import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/bloc/favorites/favorites_bloc.dart';

/// Full-screen metadata editor for local audio tracks.
class TagEditorPage extends StatefulWidget {
  const TagEditorPage({super.key, required this.song});

  final SongModel song;

  @override
  State<TagEditorPage> createState() => _TagEditorPageState();
}

class _TagEditorPageState extends State<TagEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _artistController;
  late final TextEditingController _albumController;
  late final TextEditingController _albumArtistController;
  late final TextEditingController _genreController;
  late final TextEditingController _yearController;
  late final TextEditingController _trackController;
  late final TextEditingController _discController;

  late final String _initialTitle;
  late final String _initialArtist;
  late final String _initialAlbum;
  late final String _initialAlbumArtist;
  late final String _initialGenre;
  late final String _initialYear;
  late final String _initialTrack;
  late final String _initialDisc;

  bool _isSaving = false;
  bool _allowDiscardPop = false;

  bool get _isMp3 =>
      (widget.song.mimeType?.toLowerCase() == 'audio/mpeg') ||
      widget.song.data.toLowerCase().endsWith('.mp3');

  bool get _hasChanges =>
      _titleController.text.trim() != _initialTitle ||
      _artistController.text.trim() != _initialArtist ||
      _albumController.text.trim() != _initialAlbum ||
      _albumArtistController.text.trim() != _initialAlbumArtist ||
      _genreController.text.trim() != _initialGenre ||
      _yearController.text.trim() != _initialYear ||
      _trackController.text.trim() != _initialTrack ||
      _discController.text.trim() != _initialDisc;

  @override
  void initState() {
    super.initState();
    _initialTitle = widget.song.title.trim();
    _initialArtist = widget.song.artist == '<unknown>'
        ? ''
        : (widget.song.artist ?? '').trim();
    _initialAlbum = widget.song.album == '<unknown>'
        ? ''
        : (widget.song.album ?? '').trim();
    _initialAlbumArtist = (widget.song.albumArtist ?? '').trim();
    _initialGenre = (widget.song.genre ?? '').trim();
    _initialYear = (widget.song.year != null && widget.song.year! > 0)
        ? '${widget.song.year}'
        : '';
    final t = widget.song.resolvedTrackNumber;
    _initialTrack = t > 0 ? '$t' : '';
    final d =
        widget.song.explicitDiscNumber ??
        int.tryParse((widget.song.discNumber ?? '').split('/').first.trim());
    _initialDisc = d != null ? '$d' : '';

    _titleController = TextEditingController(text: _initialTitle);
    _artistController = TextEditingController(text: _initialArtist);
    _albumController = TextEditingController(text: _initialAlbum);
    _albumArtistController = TextEditingController(text: _initialAlbumArtist);
    _genreController = TextEditingController(text: _initialGenre);
    _yearController = TextEditingController(text: _initialYear);
    _trackController = TextEditingController(text: _initialTrack);
    _discController = TextEditingController(text: _initialDisc);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _artistController.dispose();
    _albumController.dispose();
    _albumArtistController.dispose();
    _genreController.dispose();
    _yearController.dispose();
    _trackController.dispose();
    _discController.dispose();
    super.dispose();
  }

  Future<void> _confirmDiscard() async {
    final l10n = AppLocalizations.of(context);
    final discard = await showAppConfirmDialog(
      context: context,
      title: l10n.tr('discardChanges'),
      message: l10n.tr('discardChangesMsg'),
      confirmLabel: l10n.tr('discard'),
      isDestructive: true,
      icon: Icons.warning_amber_rounded,
    );
    if (!discard || !mounted) return;
    setState(() => _allowDiscardPop = true);
    Navigator.of(context).pop();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isSaving = true);
    try {
      final mediaLibrary = sl.isRegistered<MediaLibrary>()
          ? sl<MediaLibrary>()
          : MediaLibrary();
      final result = await mediaLibrary.updateSongTags(
        id: widget.song.id,
        title: title,
        artist: _artistController.text.trim(),
        album: _albumController.text.trim(),
        albumArtist: _albumArtistController.text.trim(),
        genre: _genreController.text.trim(),
        year: _yearController.text.trim(),
        track: _trackController.text.trim(),
        disc: _discController.text.trim(),
        path: widget.song.data,
        mimeType: widget.song.mimeType,
      );
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      if (!result.isSuccess) {
        final msg = switch (result.status) {
          TagUpdateStatus.unsupported => l10n.tr('tagFormatUnsupported'),
          TagUpdateStatus.permissionDenied => l10n.tr('tagPermissionDenied'),
          _ => l10n.tr('tagUpdateFailed'),
        };
        AppSnackBar.show(context, msg, isError: true);
        return;
      }

      ArtworkMemoryCache.invalidate(widget.song.id, ArtworkKind.audio);
      ArtworkColorExtractor.invalidate(widget.song.id, ArtworkKind.audio);
      if (widget.song.albumId != null) {
        ArtworkMemoryCache.invalidate(widget.song.albumId!, ArtworkKind.album);
        ArtworkColorExtractor.invalidate(
          widget.song.albumId!,
          ArtworkKind.album,
        );
      }
      try {
        final homeBloc = context.read<LibraryBloc>();
        homeBloc.add(GetSongsEvent());
        homeBloc.add(GetAlbumsEvent(forceRefresh: true));
        homeBloc.add(GetArtistsEvent(forceRefresh: true));
        homeBloc.add(GetGenresEvent(forceRefresh: true));
      } catch (_) {}
      try {
        context.read<FavoritesBloc>().add(FetchFavorites());
      } catch (_) {}

      setState(() => _allowDiscardPop = true);
      final successMsg = result.status == TagUpdateStatus.mediaStoreOnly
          ? l10n.tr('tagsUpdatedMediaStoreOnly')
          : l10n.tr('tagsUpdated');
      AppSnackBar.show(context, successMsg);
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        AppSnackBar.show(
          context,
          AppLocalizations.of(context).tr('tagUpdateFailed'),
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration(BuildContext context, String label) {
    final colorScheme = Theme.of(context).colorScheme;
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: ThemeColors.cardSurface(context),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: ThemeColors.borderColor(context)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: ThemeColors.borderColor(context)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final canSave =
        !_isSaving && _hasChanges && _titleController.text.trim().isNotEmpty;

    final ext = widget.song.fileExtension.toUpperCase();
    final sizeMb = (widget.song.size / (1024 * 1024)).toStringAsFixed(2);
    final kbps = widget.song.bitrateKbps;
    final metaSummary = [
      if (ext.isNotEmpty) ext,
      if (kbps != null) '$kbps kbps',
      '$sizeMb MB',
    ].join(' • ');

    return PopScope(
      canPop: _allowDiscardPop || (!_hasChanges && !_isSaving),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_isSaving) return;
        if (_hasChanges) _confirmDiscard();
      },
      child: ThemedScaffold(
        title: l10n.tr('editTags'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: canSave ? _save : null,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSaving
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.onPrimary,
                      ),
                    )
                  : Text(l10n.tr('save')),
            ),
          ),
        ],
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: ThemeColors.cardSurface(context),
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: ThemeColors.borderColor(context)),
              ),
              child: Row(
                children: [
                  CachedArtwork(
                    id: widget.song.albumId ?? 0,
                    type: ArtworkKind.album,
                    fallbackAudioId: widget.song.id,
                    size: 64,
                    decodeSize: 256,
                    borderRadius: 12,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.song.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          metaSummary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (!_isMp3) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.tr('tagNonMp3Note'),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: colorScheme.onSurface.withValues(alpha: 0.74),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            _sectionLabel(context, l10n.tr('tagSectionTrack')),
            TextField(
              controller: _titleController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.next,
              decoration: _fieldDecoration(context, l10n.tr('titleLabel')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _artistController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.next,
              decoration: _fieldDecoration(context, l10n.tr('artistLabel')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _albumController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.next,
              decoration: _fieldDecoration(context, l10n.tr('albumLabel')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _albumArtistController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.next,
              decoration: _fieldDecoration(
                context,
                l10n.tr('albumArtistLabel'),
              ),
            ),
            const SizedBox(height: 20),
            _sectionLabel(context, l10n.tr('tagSectionClassification')),
            TextField(
              controller: _genreController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.next,
              decoration: _fieldDecoration(context, l10n.tr('genreLabel')),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(16);
                final stackFields = constraints.maxWidth < 400 || scale > 20;
                final fieldWidth = stackFields
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 20) / 3;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: fieldWidth,
                      child: TextField(
                        controller: _yearController,
                        onChanged: (_) => setState(() {}),
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        decoration: _fieldDecoration(
                          context,
                          l10n.tr('yearLabel'),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: fieldWidth,
                      child: TextField(
                        controller: _trackController,
                        onChanged: (_) => setState(() {}),
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        decoration: _fieldDecoration(
                          context,
                          l10n.tr('trackLabel'),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: fieldWidth,
                      child: TextField(
                        controller: _discController,
                        onChanged: (_) => setState(() {}),
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          if (canSave) _save();
                        },
                        decoration: _fieldDecoration(
                          context,
                          l10n.tr('discLabel'),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Text(
              '${l10n.tr('pathLabel')}: ${widget.song.data}',
              style: TextStyle(
                fontSize: 11.5,
                color: colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
