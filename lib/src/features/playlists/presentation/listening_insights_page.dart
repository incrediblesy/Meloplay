import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/helpers/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/album_grouper.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/shared/layout/app_segmented_button.dart';
import 'package:meloplay/src/core/shared/layout/themed_scaffold.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/core/theme/design_tokens.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/listening_insights_card.dart';

/// Dedicated local-first listening insights page backed by calendar-correct
/// daily buckets and lifetime play counts (P03).
class ListeningInsightsPage extends StatefulWidget {
  const ListeningInsightsPage({super.key, this.repository});

  final SongRepository? repository;

  @override
  State<ListeningInsightsPage> createState() => _ListeningInsightsPageState();
}

class _ListeningInsightsPageState extends State<ListeningInsightsPage> {
  ListeningStatsPeriod _period = ListeningStatsPeriod.week;
  ListeningStatsSummary _summary = const ListeningStatsSummary(
    period: ListeningStatsPeriod.week,
    listeningDuration: Duration.zero,
    plays: 0,
  );
  ListeningStatsSummary _previousSummary = const ListeningStatsSummary(
    period: ListeningStatsPeriod.week,
    listeningDuration: Duration.zero,
    plays: 0,
  );
  List<DailyListeningEntry> _series = const [];
  List<SongModel> _mostPlayed = const [];
  List<({String label, int plays, ArtistModel artist})> _topArtists = const [];
  List<({String label, String subtitle, int plays, AlbumModel album})>
  _topAlbums = const [];
  Map<String, int> _playCounts = const {};
  int _totalPlays = 0;
  int? _selectedBarIndex;
  StreamSubscription<void>? _statsSub;
  bool _loading = true;

  SongRepository? get _repo {
    if (widget.repository != null) return widget.repository;
    return sl.isRegistered<SongRepository>() ? sl<SongRepository>() : null;
  }

  @override
  void initState() {
    super.initState();
    _statsSub = _repo?.statsStream.listen((_) {
      if (mounted) unawaited(_loadData());
    });
    unawaited(_loadData());
  }

  @override
  void dispose() {
    _statsSub?.cancel();
    super.dispose();
  }

  Future<void> _loadData() async {
    final repo = _repo;
    if (repo == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final summary = repo.getListeningStats(_period);
      final previousSummary = repo.getPreviousPeriodListeningStats(_period);
      final series = repo.getListeningDailySeries(_period);
      final periodCounts = repo.getSongPlayCountsForPeriod(_period);
      final allPlayed = await repo.getMostPlayedSongsForPeriod(
        _period,
        limit: 50,
      );
      final mostPlayed = allPlayed.take(10).toList();
      final totalPlays = mostPlayed.fold<int>(
        0,
        (sum, s) => sum + (periodCounts[s.id.toString()] ?? 0),
      );
      final counts = <String, int>{
        for (final s in allPlayed)
          s.id.toString(): periodCounts[s.id.toString()] ?? 0,
      };

      final artistPlays = <String, int>{};
      final artistSongs = <String, List<SongModel>>{};
      for (final s in allPlayed) {
        final artist = (s.artist ?? '').trim();
        if (artist.isEmpty || artist.toLowerCase() == '<unknown>') continue;
        final c = counts[s.id.toString()] ?? 0;
        if (c > 0) {
          artistPlays[artist] = (artistPlays[artist] ?? 0) + c;
          artistSongs.putIfAbsent(artist, () => []).add(s);
        }
      }
      final topArtists = artistPlays.entries.map((e) {
        final songsForArtist = artistSongs[e.key] ?? const <SongModel>[];
        final rep = songsForArtist.first;
        final albumIds = songsForArtist
            .map((s) => s.albumId)
            .whereType<int>()
            .toSet();
        final model = ArtistModel({
          '_id': rep.artistId ?? 0,
          'artist': e.key,
          'number_of_tracks': songsForArtist.length,
          'number_of_albums': albumIds.length,
        });
        return (label: e.key, plays: e.value, artist: model);
      }).toList()..sort((a, b) => b.plays.compareTo(a.plays));

      final groupedAlbums = AlbumGrouper.group(allPlayed);
      final topAlbums =
          <({String label, String subtitle, int plays, AlbumModel album})>[];
      for (final g in groupedAlbums) {
        if (g.album.album == AlbumGrouper.unknownAlbumLabel) continue;
        final albumPlays = g.songs.fold<int>(
          0,
          (sum, s) => sum + (counts[s.id.toString()] ?? 0),
        );
        if (albumPlays > 0) {
          topAlbums.add((
            label: g.album.album,
            subtitle: g.album.artist ?? '',
            plays: albumPlays,
            album: g.album,
          ));
        }
      }
      topAlbums.sort((a, b) => b.plays.compareTo(a.plays));

      if (!mounted) return;
      setState(() {
        _summary = summary;
        _previousSummary = previousSummary;
        _series = series;
        _mostPlayed = mostPlayed;
        _topArtists = topArtists.take(5).toList();
        _topAlbums = topAlbums.take(5).toList();
        _playCounts = counts;
        _totalPlays = totalPlays;
        _selectedBarIndex = null;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmAndClear() async {
    final repo = _repo;
    if (repo == null) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.tr('clearStats')),
        content: Text(l10n.tr('clearStatsConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.tr('clearStats')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await repo.clearListeningStats();
    if (!mounted) return;
    AppSnackBar.show(context, l10n.tr('statsCleared'));
    await _loadData();
  }

  String _formatDuration(AppLocalizations l10n, Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes % 60;
    if (hours > 0) {
      return '$hours ${l10n.tr('unitHr')} $mins ${l10n.tr('unitMin')}';
    }
    if (mins > 0) return '$mins ${l10n.tr('unitMin')}';
    return '${d.inSeconds} ${l10n.tr('unitSec')}';
  }

  String? _formatDeltaPercent(
    int current,
    int previous,
    AppLocalizations l10n,
  ) {
    if (previous <= 0) return null;
    final pct = (((current - previous) / previous) * 100).round();
    final sign = pct > 0 ? '+' : '';
    return '$sign$pct% ${l10n.tr('vsPreviousPeriod')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;

    return ThemedScaffold(
      title: l10n.tr('listeningInsights'),
      actions: [
        IconButton(
          onPressed: _confirmAndClear,
          icon: const Icon(Icons.delete_outline_rounded),
          tooltip: l10n.tr('clearStats'),
        ),
      ],
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                0,
                AppSpacing.sm,
                0,
                AppSpacing.xl,
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SegmentedButton<ListeningStatsPeriod>(
                        showSelectedIcon: false,
                        style: appSegmentedButtonStyle(context),
                        segments: [
                          ButtonSegment(
                            value: ListeningStatsPeriod.day,
                            label: Text(
                              l10n.tr('periodToday'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment(
                            value: ListeningStatsPeriod.week,
                            label: Text(
                              l10n.tr('period7Days'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment(
                            value: ListeningStatsPeriod.month,
                            label: Text(
                              l10n.tr('period30Days'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment(
                            value: ListeningStatsPeriod.allTime,
                            label: Text(
                              l10n.tr('periodAllTime'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {_period},
                        onSelectionChanged: (sel) {
                          setState(() => _period = sel.first);
                          unawaited(_loadData());
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: _SummaryTile(
                              icon: Icons.schedule_rounded,
                              label: l10n.tr('listeningTime'),
                              value: _formatDuration(
                                l10n,
                                _summary.listeningDuration,
                              ),
                              deltaLabel:
                                  _period == ListeningStatsPeriod.allTime
                                  ? null
                                  : _formatDeltaPercent(
                                      _summary.listeningDuration.inSeconds,
                                      _previousSummary
                                          .listeningDuration
                                          .inSeconds,
                                      l10n,
                                    ),
                              isPositiveDelta:
                                  _summary.listeningDuration.inSeconds >=
                                  _previousSummary.listeningDuration.inSeconds,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.smMd),
                          Expanded(
                            child: _SummaryTile(
                              icon: Icons.play_circle_outline_rounded,
                              label: l10n.tr('totalPlays'),
                              value: '${_summary.plays}',
                              deltaLabel:
                                  _period == ListeningStatsPeriod.allTime
                                  ? null
                                  : _formatDeltaPercent(
                                      _summary.plays,
                                      _previousSummary.plays,
                                      l10n,
                                    ),
                              isPositiveDelta:
                                  _summary.plays >= _previousSummary.plays,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: ThemeColors.surfaceSubtle(context),
                          borderRadius: BorderRadius.circular(AppRadius.card),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.tr('listeningActivity'),
                              style: TextStyle(
                                fontSize: AppSizing.sectionTitle,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.smMd),
                            if (_series.every(
                              (e) => e.seconds == 0 && e.plays == 0,
                            ))
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: AppSpacing.md,
                                ),
                                child: Text(
                                  l10n.tr('noListeningActivityYet'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: ThemeColors.onSurfaceMuted(context),
                                  ),
                                ),
                              )
                            else ...[
                              _DailyBarChart(
                                series: _series,
                                selectedIndex: _selectedBarIndex,
                                onSelectBar: (idx) {
                                  setState(() {
                                    _selectedBarIndex = _selectedBarIndex == idx
                                        ? null
                                        : idx;
                                  });
                                },
                              ),
                              if (_selectedBarIndex != null &&
                                  _selectedBarIndex! < _series.length) ...[
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  '${_series[_selectedBarIndex!].dayKey}: '
                                  '${_formatDuration(l10n, Duration(seconds: _series[_selectedBarIndex!].seconds))} '
                                  '• ${_series[_selectedBarIndex!].plays}×',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                      if (_mostPlayed.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.tr('mostPlayed'),
                              style: TextStyle(
                                fontSize: AppSizing.sectionTitle,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: ThemeColors.surfaceSubtle(context),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Text(
                                l10n.tr('allTimeLabel'),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: ThemeColors.onSurfaceMuted(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ListeningInsightsCard(
                          songs: _mostPlayed,
                          playCounts: _playCounts,
                          totalPlays: _totalPlays,
                        ),
                        if (_topArtists.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          _RankedBreakdownCard(
                            title: l10n.tr('topArtists'),
                            badge: l10n.tr('allTimeLabel'),
                            items: _topArtists
                                .map(
                                  (e) => (
                                    label: e.label,
                                    subtitle: '',
                                    plays: e.plays,
                                    onTap: e.artist.id > 0
                                        ? () => Navigator.of(context).pushNamed(
                                            AppRouter.artistRoute,
                                            arguments: e.artist,
                                          )
                                        : null,
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                        if (_topAlbums.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          _RankedBreakdownCard(
                            title: l10n.tr('topAlbums'),
                            badge: l10n.tr('allTimeLabel'),
                            items: _topAlbums
                                .map(
                                  (e) => (
                                    label: e.label,
                                    subtitle: e.subtitle,
                                    plays: e.plays,
                                    onTap: () => Navigator.of(context)
                                        .pushNamed(
                                          AppRouter.albumRoute,
                                          arguments: e.album,
                                        ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
                if (_mostPlayed.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.smMd),
                  for (var i = 0; i < _mostPlayed.length; i++)
                    SongListTile(
                      song: _mostPlayed[i],
                      songs: _mostPlayed,
                      trailingBadge:
                          '${_playCounts[_mostPlayed[i].id.toString()] ?? 0}×',
                    ),
                ],
              ],
            ),
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.label,
    required this.value,
    this.deltaLabel,
    this.isPositiveDelta = true,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? deltaLabel;
  final bool isPositiveDelta;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: ThemeColors.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colorScheme.primary),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: ThemeColors.onSurfaceMuted(context),
            ),
          ),
          if (deltaLabel != null) ...[
            const SizedBox(height: 4),
            Text(
              deltaLabel!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isPositiveDelta
                    ? colorScheme.primary
                    : colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RankedBreakdownCard extends StatelessWidget {
  const _RankedBreakdownCard({
    required this.title,
    required this.badge,
    required this.items,
  });

  final String title;
  final String badge;
  final List<({String label, String subtitle, int plays, VoidCallback? onTap})>
  items;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final maxPlays = items.fold<int>(1, (m, e) => math.max(m, e.plays));

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: ThemeColors.surfaceSubtle(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppSizing.sectionTitle,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: ThemeColors.surfaceRaised(context),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: ThemeColors.onSurfaceMuted(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 4),
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: items[i].onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        child: Text(
                          '${i + 1}.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: ThemeColors.onSurfaceMuted(context),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              items[i].label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            if (items[i].subtitle.isNotEmpty)
                              Text(
                                items[i].subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: ThemeColors.onSurfaceMuted(context),
                                ),
                              ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: (items[i].plays / maxPlays).clamp(
                                  0.0,
                                  1.0,
                                ),
                                minHeight: 4,
                                backgroundColor: ThemeColors.dividerSubtle(
                                  context,
                                ),
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  colorScheme.primary.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${items[i].plays}×',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                          color: colorScheme.primary,
                        ),
                      ),
                      if (items[i].onTap != null) ...[
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: ThemeColors.onSurfaceMuted(context),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DailyBarChart extends StatelessWidget {
  const _DailyBarChart({
    required this.series,
    required this.selectedIndex,
    required this.onSelectBar,
  });

  final List<DailyListeningEntry> series;
  final int? selectedIndex;
  final ValueChanged<int> onSelectBar;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final maxSeconds = series.fold<int>(
      0,
      (prev, e) => math.max(prev, e.seconds),
    );
    final denominator = maxSeconds > 0 ? maxSeconds : 1;

    return SizedBox(
      height: 120,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List<Widget>.generate(series.length, (index) {
          final entry = series[index];
          final fraction = (entry.seconds / denominator).clamp(0.0, 1.0);
          final isSelected = selectedIndex == index;
          final barColor = entry.seconds == 0
              ? ThemeColors.dividerSubtle(context)
              : (isSelected
                    ? colorScheme.primary
                    : colorScheme.primary.withValues(alpha: 0.72));
          final barHeight = entry.seconds == 0 ? 4.0 : (8.0 + fraction * 68.0);
          final showLabel =
              series.length <= 7 || index == 0 || index == series.length - 1;

          return Expanded(
            child: Semantics(
              button: true,
              label:
                  '${entry.dayKey}: ${entry.seconds ~/ 60} min, ${entry.plays} plays',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelectBar(index),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      width: series.length <= 7 ? 18 : 6,
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 16,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          showLabel ? '${entry.date.day}' : '',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: ThemeColors.onSurfaceMuted(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
