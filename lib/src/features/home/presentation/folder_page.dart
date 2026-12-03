import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';
import 'package:meloplay/src/core/shared/media_collection_header.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/home/presentation/views/folders_view.dart';

class FolderPage extends StatefulWidget {
  const FolderPage({super.key, required this.folder});

  final FolderGroup folder;

  @override
  State<FolderPage> createState() => _FolderPageState();
}

class _FolderPageState extends State<FolderPage> {
  final ScrollController _scrollController = ScrollController();
  bool _isCollapsed = false;
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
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
  void dispose() {
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    final collapsed =
        _scrollController.hasClients && _scrollController.offset > 150;
    if (collapsed != _isCollapsed) {
      setState(() => _isCollapsed = collapsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final songs = widget.folder.songs;
    final accent = _ambientColor ?? colorScheme.primary;
    final runtime = formatTotalRuntime(songs);
    final subtitleParts = <String>[
      '${songs.length} ${l10n.tr(songs.length == 1 ? 'songSingular' : 'songPlural')}',
      if (runtime.isNotEmpty) runtime,
    ];

    final collapsedBg = Color.alphaBlend(
      accent.withValues(
        alpha: Theme.of(context).brightness == Brightness.dark ? 0.24 : 0.14,
      ),
      colorScheme.surface,
    );

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: buildCollectionAmbientGradient(context, _ambientColor),
        ),
        child: CustomScrollView(
          controller: _scrollController,
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: _isCollapsed
                  ? collapsedBg.withValues(alpha: 0.94)
                  : Colors.transparent,
              surfaceTintColor: Colors.transparent,
              title: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _isCollapsed ? 1.0 : 0.0,
                child: Text(
                  widget.folder.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                child: Column(
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        color: accent.withValues(alpha: 0.18),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Icon(
                        Icons.folder_rounded,
                        size: 52,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 14),
                    MarqueeText(
                      widget.folder.name,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleParts.join(' • '),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.folder.path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colorScheme.onSurface.withValues(alpha: 0.48),
                      ),
                    ),
                    if (songs.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      PlayShuffleBar(
                        songs: songs,
                        playLabel: l10n.tr('play'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (songs.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyStateView(
                  icon: Icons.folder_open_rounded,
                  title: l10n.tr('noSongs'),
                ),
              )
            else
              SliverFixedExtentList(
                itemExtent: AppSizing.songListExtent,
                delegate: SliverChildBuilderDelegate(
                  (context, index) => RepaintBoundary(
                    child: SongListTile(song: songs[index], songs: songs),
                  ),
                  childCount: songs.length,
                  addAutomaticKeepAlives: false,
                ),
              ),
            const SliverToBoxAdapter(
              child: SizedBox(height: AppSizing.bottomBarClearance),
            ),
          ],
        ),
      ),
    );
  }
}
