import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/shared/layout/smart_collection_scaffold.dart';
import 'package:meloplay/src/core/shared/songs/song_list_tile.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/playlists/presentation/widgets/listening_insights_card.dart';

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
      final songs = await repo.getMostPlayedSongs();
      final counts = <String, int>{
        for (final song in songs)
          song.id.toString(): repo.getPlayCount(song.id.toString()),
      };
      final total = repo.getTotalPlaysForSongs(songs);
      final stats = repo.getListeningStats(_statsPeriod);
      if (!mounted) return;
      setState(() {
        _songs = songs;
        _playCounts = counts;
        _totalPlays = total;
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

    return SmartCollectionScaffold(
      title: l10n.tr('mostPlayed'),
      icon: Icons.trending_up_rounded,
      accentColor: const Color(0xFF10B981),
      songs: _songs,
      isLoading: _isLoading,
      emptyTitle: l10n.tr('noListeningHistory'),
      emptySubtitle: l10n.tr('noListeningHistorySub'),
      headerExtra: ListeningInsightsCard(
        songs: _songs,
        playCounts: _playCounts,
        totalPlays: _totalPlays,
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
        final plays = _playCounts[song.id.toString()] ?? 0;
        return SongListTile(
          song: song,
          songs: _songs,
          trailingBadge: plays > 0 ? '$plays×' : null,
        );
      },
      onRefresh: _loadMostPlayed,
    );
  }
}
