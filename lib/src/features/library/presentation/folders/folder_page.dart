import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/app/widgets/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/presentation/folders/folders_view.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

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
    final normalizedPath = widget.folder.path.replaceAll('\\', '/');

    return BlocBuilder<LibraryBloc, LibraryState>(
      buildWhen: (prev, curr) => prev.songs != curr.songs,
      builder: (context, state) {
        final songs = state.songs.isNotEmpty
            ? state.songs.where((s) {
                if (s.data.isEmpty) return false;
                final parent = File(s.data).parent.path.replaceAll('\\', '/');
                return parent == normalizedPath;
              }).toList()
            : widget.folder.songs;

        return SmartCollectionScaffold(
          title: widget.folder.name,
          icon: Icons.folder_rounded,
          emptyIcon: Icons.folder_open_rounded,
          accentColor: _ambientColor,
          songs: songs,
          isLoading: false,
          emptyTitle: l10n.tr('noSongs'),
          showHeaderWhenEmpty: true,
          collapseOffset: 150,
          onRefresh: () async {
            context.read<LibraryBloc>().add(GetSongsEvent());
          },
          headerExtra: Text(
            widget.folder.path,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppSizing.font11,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }
}
