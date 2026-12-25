import 'package:meloplay/src/features/listening_history/data/listening_history_storage.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Read/query operations for listening history and play-count summaries.
///
/// Mutation and durable receipt ownership remains in [SongRepository].
class ListeningHistoryQueries {
  ListeningHistoryQueries({
    required AppStorage storage,
    required MediaLibrary mediaLibrary,
    ListeningHistoryStorage? historyStorage,
  }) : _storage = storage,
       _mediaLibrary = mediaLibrary,
       _history = historyStorage ?? ListeningHistoryStorage(storage);

  final AppStorage _storage;
  final MediaLibrary _mediaLibrary;
  final ListeningHistoryStorage _history;

  Map<String, int> getPlayCounts() {
    final raw = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.playCountsKey,
    );
    if (raw == null) return {};
    final counts = <String, int>{};
    for (final entry in raw.entries) {
      final value = entry.value;
      if (value is num && value.isFinite && value >= 0) {
        counts[entry.key.toString()] = value.toInt();
      }
    }
    return counts;
  }

  ListeningStatsSummary getListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    if (period == ListeningStatsPeriod.allTime) {
      final lifetime = _history.lifetime(now: now);
      return ListeningStatsSummary(
        period: period,
        listeningDuration: Duration(seconds: lifetime.seconds),
        plays: lifetime.plays,
      );
    }
    return ListeningStatsTracker.summarize(_history.daily, period, now: now);
  }

  ListeningStatsSummary getPreviousPeriodListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    final raw = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.listeningStatsKey,
    );
    return ListeningStatsTracker.summarizePreviousPeriod(raw, period, now: now);
  }

  List<DailyListeningEntry> getListeningDailySeries(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    final raw = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.listeningStatsKey,
    );
    return ListeningStatsTracker.dailySeries(raw, period, now: now);
  }

  int getPlayCount(String songId) => getPlayCounts()[songId] ?? 0;

  int getTotalPlays() =>
      getPlayCounts().values.fold<int>(0, (sum, count) => sum + count);

  int getTotalPlaysForSongs(List<SongModel> songs) {
    final counts = getPlayCounts();
    return songs.fold<int>(
      0,
      (sum, song) => sum + (counts[song.id.toString()] ?? 0),
    );
  }

  Map<String, int> getSongPlayCountsForPeriod(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    final rawDaily = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.dailySongPlaysKey,
    );
    return ListeningStatsTracker.summarizeSongPlaysForPeriod(
      rawDaily,
      period,
      lifetimePlayCounts: period == ListeningStatsPeriod.allTime
          ? getPlayCounts()
          : null,
      now: now,
    );
  }

  Future<List<SongModel>> getMostPlayedSongsForPeriod(
    ListeningStatsPeriod period, {
    int limit = 50,
    DateTime? now,
  }) async {
    final counts = getSongPlayCountsForPeriod(period, now: now);
    if (counts.isEmpty) return [];
    final songs = await _mediaLibrary.querySongs();
    final ranked = <MapEntry<SongModel, int>>[
      for (final song in songs)
        if ((counts[song.id.toString()] ?? 0) > 0)
          MapEntry(song, counts[song.id.toString()]!),
    ]..sort((a, b) => b.value.compareTo(a.value));
    return ranked.take(limit).map((entry) => entry.key).toList();
  }

  Future<List<SongModel>> getMostPlayedSongs({int limit = 50}) async {
    final counts = getPlayCounts();
    if (counts.isEmpty) return [];
    final songs = await _mediaLibrary.querySongs();
    final played =
        songs.where((song) => (counts[song.id.toString()] ?? 0) > 0).toList()
          ..sort(
            (a, b) => (counts[b.id.toString()] ?? 0).compareTo(
              counts[a.id.toString()] ?? 0,
            ),
          );
    return played.length > limit ? played.sublist(0, limit) : played;
  }
}
