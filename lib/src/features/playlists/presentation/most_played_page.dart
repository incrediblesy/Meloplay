import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/empty_state_view.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:meloplay/src/core/shared/player_bottom_app_bar.dart';
import 'package:meloplay/src/core/shared/song_list_tile.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class MostPlayedPage extends StatefulWidget {
  const MostPlayedPage({super.key, this.repository});

  final SongRepository? repository;

  @override
  State<MostPlayedPage> createState() => _MostPlayedPageState();
}

class _MostPlayedPageState extends State<MostPlayedPage> {
  List<SongModel> _songs = [];
  Map<String, int> _playCounts = const {};
  int _totalPlays = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMostPlayed();
  }

  Future<void> _loadMostPlayed() async {
    final repo = widget.repository ?? sl<SongRepository>();
    final songs = await repo.getMostPlayedSongs();
    final counts = <String, int>{
      for (final song in songs) song.id.toString(): repo.getPlayCount(song.id.toString()),
    };
    final total = repo.getTotalPlaysForSongs(songs);
    if (!mounted) return;
    setState(() {
      _songs = songs;
      _playCounts = counts;
      _totalPlays = total;
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final l10n = AppLocalizations.of(context);

    return ThemedScaffold(
      title: l10n.tr('mostPlayed'),
      extendBody: true,
      bottomNavigationBar: const PlayerBottomAppBar(),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _songs.isEmpty
          ? EmptyStateView(
              icon: Icons.trending_up_rounded,
              title: l10n.tr('noListeningHistory'),
              subtitle: l10n.tr('noListeningHistorySub'),
            )
          : RefreshIndicator(
              onRefresh: _loadMostPlayed,
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${_songs.length} ${l10n.tr(_songs.length == 1 ? 'songSingular' : 'songPlural')} • ${l10n.tr('totalPlays')}: $_totalPlays',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _ListeningInsightsCard(
                            songs: _songs,
                            playCounts: _playCounts,
                            totalPlays: _totalPlays,
                          ),
                          const SizedBox(height: 12),
                          PlayShuffleBar(songs: _songs),
                        ],
                      ),
                    ),
                  ),
                  SliverFixedExtentList(
                    itemExtent: 68,
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => RepaintBoundary(
                        child: SongListTile(song: _songs[index], songs: _songs),
                      ),
                      childCount: _songs.length,
                      addAutomaticKeepAlives: false,
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 100)),
                ],
              ),
            ),
    );
  }
}

class _ListeningInsightsCard extends StatelessWidget {
  const _ListeningInsightsCard({
    required this.songs,
    required this.playCounts,
    required this.totalPlays,
  });

  final List<SongModel> songs;
  final Map<String, int> playCounts;
  final int totalPlays;

  int _weightFor(SongModel song) => playCounts[song.id.toString()] ?? 1;

  String _mostPlayedValue(String? Function(SongModel song) selector) {
    final counts = <String, int>{};
    for (final song in songs) {
      final v = selector(song)?.trim();
      if (v == null || v.isEmpty || v == '<unknown>') continue;
      counts[v] = (counts[v] ?? 0) + _weightFor(song);
    }
    if (counts.isEmpty) return 'Unknown';
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }

  String _formatTotalDuration() {
    final totalMs = songs.fold<int>(
      0,
      (sum, s) => sum + ((s.duration ?? 0) * _weightFor(s)),
    );
    final dur = Duration(milliseconds: totalMs);
    final h = dur.inHours;
    final m = dur.inMinutes.remainder(60);
    return h > 0 ? '${h}h ${m}m' : '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topArtist = _mostPlayedValue((s) => s.artist);
    final topAlbum = _mostPlayedValue((s) => s.album);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: ThemeColors.cardSurface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _InsightMetric(
                  icon: Icons.play_circle_outline_rounded,
                  label: AppLocalizations.of(context).tr('totalPlays'),
                  value: '$totalPlays',
                ),
                const SizedBox(width: 12),
                _InsightMetric(
                  icon: Icons.schedule_rounded,
                  label: AppLocalizations.of(context).tr('listeningTime'),
                  value: _formatTotalDuration(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(
              height: 1,
              color: colorScheme.outlineVariant.withValues(
                alpha: isDark ? 0.16 : 0.3,
              ),
            ),
            const SizedBox(height: 10),
            _InsightRow(
              icon: Icons.person_outline_rounded,
              label: AppLocalizations.of(context).tr('topArtist'),
              value: topArtist,
            ),
            const SizedBox(height: 8),
            _InsightRow(
              icon: Icons.album_outlined,
              label: AppLocalizations.of(context).tr('topAlbum'),
              value: topAlbum,
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightRow extends StatelessWidget {
  const _InsightRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 16, color: colorScheme.primary),
        const SizedBox(width: 6),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: MarqueeText(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _InsightMetric extends StatelessWidget {
  const _InsightMetric({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: colorScheme.primary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
