import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/shared/media/presentation/collections/smart_collection_scaffold.dart';
import 'package:meloplay/src/shared/media/presentation/songs/song_list_tile.dart';
import 'package:meloplay/src/features/listening_history/data/listening_insights.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/listening_insights_card.dart';

class MostPlayedPage extends StatefulWidget {
  const MostPlayedPage({super.key, this.repository});

  final SongRepository? repository;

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

  SongRepository get _repo => widget.repository ?? sl<SongRepository>();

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
    } catch (_) {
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
              topArtist: insights.artists.firstOrNull?.artist.artist,
              topAlbum: insights.albums.firstOrNull?.album.album,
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
