import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/app/widgets/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/app/widgets/songs/song_list_tile.dart';
import 'package:meloplay/src/features/listening_history/data/listening_insights.dart';
import 'package:meloplay/src/features/library/data/song_catalog.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/listening_insights_card.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';

class MostPlayedPage extends StatefulWidget {
  const MostPlayedPage({super.key, this.repository});

  final SongCatalog? repository;

  @override
  State<MostPlayedPage> createState() => _MostPlayedPageState();
}

class _MostPlayedPageState extends State<MostPlayedPage> {
  ListeningInsights? _insights;
  int _listedPlays = 0;
  Duration _estimatedTrackTime = Duration.zero;
  bool _isLoading = true;
  ListeningStatsPeriod _statsPeriod = ListeningStatsPeriod.week;
  ListeningStatsSummary? _statsSummary;

  SongCatalog get _repo =>
      widget.repository ?? AppScope.require<SongCatalog>(context);

  @override
  void initState() {
    super.initState();
    unawaited(_loadMostPlayed());
  }

  Future<void> _loadMostPlayed() async {
    try {
      final repo = _repo;
      final insights = await ListeningInsights.load(
        repo,
        ListeningStatsPeriod.allTime,
        trackLimit: 50,
      );
      final stats = repo.getListeningStats(_statsPeriod);
      var listedPlays = 0;
      var estimatedMs = 0;
      for (final song in insights.tracks) {
        final count = insights.counts[song.id.toString()] ?? 0;
        listedPlays += count;
        estimatedMs += count * (song.duration ?? 0);
      }
      if (!mounted) return;
      setState(() {
        _insights = insights;
        _listedPlays = listedPlays;
        _estimatedTrackTime = Duration(milliseconds: estimatedMs);
        _statsSummary = stats;
        _isLoading = false;
      });
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'MostPlayedPage',
        ),
      );
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _onPeriodChanged(ListeningStatsPeriod period) {
    setState(() {
      _statsPeriod = period;
      _statsSummary = _repo.getListeningStats(period);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final insights = _insights;
    final songs = insights?.tracks ?? const <SongModel>[];

    return SmartCollectionScaffold(
      title: l10n.tr('mostPlayed'),
      icon: Icons.trending_up_rounded,
      accentColor: const Color(0xFF10B981),
      songs: songs,
      isLoading: _isLoading,
      emptyTitle: l10n.tr('noListeningHistory'),
      emptySubtitle: l10n.tr('noListeningHistorySub'),
      headerExtra: insights == null
          ? null
          : ListeningInsightsCard(
              totalPlays: _listedPlays,
              duration: _estimatedTrackTime,
              estimatedTrackTime: true,
              topArtist: insights.artists.firstOrNull == null
                  ? null
                  : l10n.mediaLabel(
                      insights.artists.firstOrNull!.artist.artist,
                    ),
              topAlbum: insights.albums.firstOrNull == null
                  ? null
                  : l10n.mediaLabel(insights.albums.firstOrNull!.album.album),
              periodSummary:
                  _statsSummary != null &&
                      (_statsSummary!.plays > 0 ||
                          _statsSummary!.listeningDuration > Duration.zero)
                  ? _statsSummary
                  : null,
              selectedPeriod: _statsPeriod,
              onPeriodChanged: _onPeriodChanged,
            ),
      itemBuilder: (context, song, index) {
        final plays = insights?.counts[song.id.toString()] ?? 0;
        return SongListTile(
          song: song,
          songs: songs,
          trailingBadge: plays > 0 ? '$plays×' : null,
        );
      },
      onRefresh: _loadMostPlayed,
    );
  }
}
