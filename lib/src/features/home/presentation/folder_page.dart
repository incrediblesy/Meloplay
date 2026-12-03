import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/smart_collection_scaffold.dart';
import 'package:meloplay/src/features/home/presentation/views/folders_view.dart';

class FolderPage extends StatefulWidget {
  const FolderPage({super.key, required this.folder});

  final FolderGroup folder;

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> {
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    if (widget.folder.songs.isNotEmpty) {
      final firstId = widget.folder.songs.first.id;
      _ambientColor = ArtworkColorExtractor.peek(firstId);
      if (_ambientColor == null) {
        unawaited(
          ArtworkColorExtractor.extractForSong(firstId).then((color) {
            if (!mounted || color == null) return;
            setState(() => _ambientColor = color);
          }),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return SmartCollectionScaffold(
      title: widget.folder.name,
      icon: Icons.folder_rounded,
      emptyIcon: Icons.folder_open_rounded,
      accentColor: _ambientColor,
      songs: widget.folder.songs,
      isLoading: false,
      emptyTitle: l10n.tr('noSongs'),
      showHeaderWhenEmpty: true,
      collapseOffset: 150,
      headerExtra: Text(
        widget.folder.path,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11.5,
          color: colorScheme.onSurface.withValues(alpha: 0.48),
        ),
      ),
    );
  }
}
