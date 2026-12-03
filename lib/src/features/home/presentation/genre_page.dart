import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/artwork_color_extractor.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';
import 'package:meloplay/src/core/shared/media_collection_header.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class GenrePage extends StatefulWidget {
  const GenrePage({super.key, required this.genre, this.repository});

  final GenreModel genre;
  final HomeRepository? repository;

  @override
  State<GenrePage> createState() => _GenrePageState();
}

class _GenrePageState extends State<GenrePage> {
  final ScrollController _scrollController = ScrollController();
  List<SongModel> _songs = [];
  bool _isLoading = true;
  bool _isCollapsed = false;
  Color? _ambientColor;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    _loadSongs();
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

  Future<void> _loadSongs() async {
    final repo = widget.repository ?? sl<HomeRepository>();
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
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final accent = _ambientColor ?? colorScheme.primary;
    final runtime = _isLoading ? '' : formatTotalRuntime(_songs);
    final subtitleParts = <String>[
      '${_songs.length} ${l10n.tr(_songs.length == 1 ? 'songSingular' : 'songPlural')}',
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
          gradient: buildCollectionAmbientGradient(context, accent),
        ),
        child: RefreshIndicator(
          onRefresh: _loadSongs,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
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
                    widget.genre.genre,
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
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              accent.withValues(alpha: 0.85),
                              accent.withValues(alpha: 0.45),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.34),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.music_note_rounded,
                          size: 52,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 14),
                      MarqueeText(
                        widget.genre.genre,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          color: colorScheme.onSurface,
                        ),
                      ),
                      if (!_isLoading) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitleParts.join(' • '),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.64,
                            ),
                          ),
                        ),
                      ],
                      if (_songs.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        PlayShuffleBar(
                          songs: _songs,
                          playLabel: l10n.tr('play'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_isLoading)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_songs.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyStateView(
                    icon: Icons.category_outlined,
                    title: l10n.tr('noSongs'),
                  ),
                )
              else
                SliverFixedExtentList(
                  itemExtent: AppSizing.songListExtent,
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => RepaintBoundary(
                      child: SongListTile(
                        song: _songs[index],
                        songs: _songs,
                      ),
                    ),
                    childCount: _songs.length,
                    addAutomaticKeepAlives: false,
                  ),
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSizing.bottomBarClearance),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
