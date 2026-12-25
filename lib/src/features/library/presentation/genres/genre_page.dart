import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/widgets/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/features/library/data/library_catalog.dart';

class GenrePage extends StatefulWidget {
  const GenrePage({super.key, required this.genre, this.repository});

  final GenreModel genre;
  final LibraryCatalog? repository;

  @override
  State<GenrePage> createState() => _GenrePageState();
}

class _GenrePageState extends State<GenrePage> {
  List<SongModel> _songs = [];
  bool _isLoading = true;
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    _loadSongs();
  }

  Future<void> _loadSongs() async {
    try {
      final repo =
          widget.repository ?? AppScope.require<LibraryCatalog>(context);
      final songs = await repo.getSongsByGenre(widget.genre.id);
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _isLoading = false;
      });
      if (_ambientColor == null && songs.isNotEmpty) {
        unawaited(
          ArtworkColorExtractor.extractForSong(songs.first.id).then((color) {
            if (!mounted || color == null) return;
            setState(() => _ambientColor = color);
          }),
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SmartCollectionScaffold(
      title: widget.genre.genre,
      icon: Icons.music_note_rounded,
      emptyIcon: Icons.category_outlined,
      accentColor: _ambientColor ?? Theme.of(context).colorScheme.primary,
      songs: _songs,
      isLoading: _isLoading,
      emptyTitle: l10n.tr('noSongs'),
      showHeaderWhenEmpty: true,
      collapseOffset: 150,
      onRefresh: _loadSongs,
    );
  }
}
