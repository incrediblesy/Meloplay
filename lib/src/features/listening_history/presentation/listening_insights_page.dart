import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/design_system/widgets/app_snackbar.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/core/design_system/widgets/app_segmented_button.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_dialog.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/listening_history/data/listening_insights.dart';
import 'package:meloplay/src/features/library/data/song_catalog.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/listening_insights_card.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/daily_listening_bar_chart.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/ranked_breakdown_card.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/listening_summary_tile.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';

/// Dedicated local-first listening insights page backed by calendar-correct
/// daily buckets and lifetime play counts (P03).
class ListeningInsightsPage extends StatefulWidget {
  const ListeningInsightsPage({super.key, this.repository});

  final SongCatalog? repository;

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
  List<RankedArtist> _topArtists = const [];
  List<RankedAlbum> _topAlbums = const [];
  Map<String, int> _playCounts = const {};
  int? _selectedBarIndex;
  StreamSubscription<void>? _statsSub;
  bool _loading = true;
  bool _loadFailed = false;
  int _loadGeneration = 0;
  bool _clearing = false;

  SongCatalog? get _repo {
    if (widget.repository != null) return widget.repository;
    return AppScope.maybe<SongCatalog>(context);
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
    final generation = ++_loadGeneration;
    final repo = _repo;
    if (repo == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final insights = await ListeningInsights.load(repo, _period);
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _summary = insights.summary;
        _previousSummary = insights.previousSummary;
        _series = insights.series;
        _mostPlayed = insights.tracks;
        _topArtists = insights.artists;
        _topAlbums = insights.albums;
        _playCounts = insights.counts;
        _selectedBarIndex = null;
        _loading = false;
        _loadFailed = false;
      });
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'ListeningInsightsPage',
        ),
      );
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _loading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Future<void> _confirmAndClear() async {
    final repo = _repo;
    if (repo == null || _clearing) return;
    final l10n = AppLocalizations.of(context);
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: l10n.tr('clearStats'),
      message: l10n.tr('clearStatsConfirm'),
      confirmLabel: l10n.tr('clearStats'),
      isDestructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;
    _clearing = true;
    try {
      await repo.clearListeningStats();
      if (!mounted) return;
      AppSnackBar.show(context, l10n.tr('statsCleared'));
      await _loadData();
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'ListeningInsightsClear',
        ),
      );
      if (mounted) {
        AppSnackBar.show(context, l10n.tr('statsClearFailed'), isError: true);
      }
    } finally {
      _clearing = false;
    }
  }

  Widget _buildLoadFailure(BuildContext context, AppLocalizations l10n) {
    return AppErrorState(
      title: l10n.tr('statsLoadFailed'),
      icon: Icons.query_stats_rounded,
      retryLabel: l10n.tr('retry'),
      onRetry: () {
        setState(() {
          _loading = true;
          _loadFailed = false;
        });
        unawaited(_loadData());
      },
    );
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
    final rankingPeriod = l10n.tr(switch (_period) {
      ListeningStatsPeriod.day => 'periodToday',
      ListeningStatsPeriod.week => 'period7Days',
      ListeningStatsPeriod.month => 'period30Days',
      ListeningStatsPeriod.allTime => 'periodAllTime',
    });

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
          ? const AppLoadingView()
          : _loadFailed
          ? _buildLoadFailure(context, l10n)
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                0,
                AppSpacing.viewTop,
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
                            child: ListeningSummaryTile(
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
                            child: ListeningSummaryTile(
                              icon: Icons.play_circle_outline_rounded,
                              label: l10n.tr('totalPlays'),
                              value: MaterialLocalizations.of(context)
                                  .formatDecimal(_summary.plays),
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
                        padding: const EdgeInsets.all(AppSpacing.smMd),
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
                                    fontSize: AppSizing.font13,
                                    color: ThemeColors.onSurfaceMuted(context),
                                  ),
                                ),
                              )
                            else ...[
                              DailyListeningBarChart(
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
                                    fontSize: AppSizing.font12,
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
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.tiny,
                              ),
                              decoration: BoxDecoration(
                                color: ThemeColors.surfaceSubtle(context),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Text(
                                rankingPeriod,
                                style: TextStyle(
                                  fontSize: AppSizing.font11,
                                  fontWeight: FontWeight.w600,
                                  color: ThemeColors.onSurfaceMuted(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        ListeningInsightsCard(
                          totalPlays: _summary.plays,
                          duration: _summary.listeningDuration,
                          topArtist: _topArtists.firstOrNull == null
                              ? null
                              : l10n.mediaLabel(
                                  _topArtists.firstOrNull!.artist.artist,
                                ),
                          topAlbum: _topAlbums.firstOrNull == null
                              ? null
                              : l10n.mediaLabel(
                                  _topAlbums.firstOrNull!.album.album,
                                ),
                        ),
                        if (_topArtists.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.md),
                          RankedBreakdownCard(
                            title: l10n.tr('topArtists'),
                            badge: rankingPeriod,
                            items: _topArtists
                                .map(
                                  (e) => (
                                    label: l10n.mediaLabel(e.artist.artist),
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
                          RankedBreakdownCard(
                            title: l10n.tr('topAlbums'),
                            badge: rankingPeriod,
                            items: _topAlbums
                                .map(
                                  (e) => (
                                    label: l10n.mediaLabel(e.album.album),
                                    subtitle: l10n.mediaLabel(
                                      e.album.artist,
                                      fallback: '',
                                    ),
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
