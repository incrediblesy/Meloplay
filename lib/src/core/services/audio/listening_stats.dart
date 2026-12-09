import 'package:meloplay/src/core/media/media_library.dart';

/// Supported summary periods for local listening statistics.
enum ListeningStatsPeriod { day, week, month }

/// Aggregated local listening statistics for a given [ListeningStatsPeriod].
class ListeningStatsSummary {
  const ListeningStatsSummary({
    required this.period,
    required this.listeningDuration,
    required this.plays,
  });

  final ListeningStatsPeriod period;
  final Duration listeningDuration;
  final int plays;
}

/// Compact summary of a recently played album derived from real playback order.
class RecentAlbumEntry {
  const RecentAlbumEntry({
    required this.albumId,
    required this.albumName,
    required this.artistName,
    required this.representativeSong,
  });

  final int albumId;
  final String albumName;
  final String artistName;
  final SongModel representativeSong;
}

/// Tracks real active listening wall-clock seconds without fabricating time
/// from raw seek jumps or duplicate events, and summarizes bounded daily
/// buckets (`YYYY-MM-DD -> {seconds, plays}`) stored locally in Hive.
class ListeningStatsTracker {
  static const int maxRetainedDays = 90;
  static const int maxTickSeconds = 5;

  DateTime? _activeSegmentStart;
  int _pendingMs = 0;

  /// Records a playback state tick. Accumulates millisecond deltas so frequent
  /// 200ms `positionStream` updates add up accurately, and returns whole seconds
  /// ready to flush (when [flush] is true, paused, or >= 15s accumulated).
  int recordTick({required bool isPlaying, DateTime? now, bool flush = false}) {
    final ts = now ?? DateTime.now();
    final prev = _activeSegmentStart;
    if (prev != null) {
      final deltaMs = ts.difference(prev).inMilliseconds;
      if (deltaMs > 0 && deltaMs <= maxTickSeconds * 1000) {
        _pendingMs += deltaMs;
      }
    }
    _activeSegmentStart = isPlaying ? ts : null;

    final wholeSeconds = _pendingMs ~/ 1000;
    if (wholeSeconds > 0 && (flush || !isPlaying || wholeSeconds >= 15)) {
      _pendingMs %= 1000;
      return wholeSeconds;
    }
    return 0;
  }

  /// Resets in-memory session state (e.g. on queue clear or stop).
  void reset() {
    _activeSegmentStart = null;
    _pendingMs = 0;
  }

  /// Formats [date] as local calendar day `YYYY-MM-DD`.
  static String dayKey(DateTime date) {
    final local = date.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Merges [addedSeconds] and [addedPlays] into [rawBuckets] for [now]'s local
  /// calendar day and prunes buckets older than [maxRetainedDays].
  static Map<String, Map<String, int>> recordIntoBuckets(
    Map<dynamic, dynamic>? rawBuckets, {
    int addedSeconds = 0,
    int addedPlays = 0,
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).toLocal();
    final cutoff = DateTime(
      ts.year,
      ts.month,
      ts.day,
    ).subtract(const Duration(days: maxRetainedDays - 1));

    final result = <String, Map<String, int>>{};
    if (rawBuckets != null) {
      for (final entry in rawBuckets.entries) {
        final key = entry.key.toString();
        final parsedDate = _parseDayKey(key);
        if (parsedDate == null || parsedDate.isBefore(cutoff)) continue;
        final val = entry.value;
        if (val is Map) {
          final sec = (val['seconds'] as num?)?.toInt() ?? 0;
          final plays = (val['plays'] as num?)?.toInt() ?? 0;
          if (sec >= 0 && plays >= 0) {
            result[key] = {'seconds': sec, 'plays': plays};
          }
        }
      }
    }

    if (addedSeconds > 0 || addedPlays > 0) {
      final today = dayKey(ts);
      final current = result[today] ?? {'seconds': 0, 'plays': 0};
      result[today] = {
        'seconds': (current['seconds'] ?? 0) + addedSeconds.clamp(0, 86400),
        'plays': (current['plays'] ?? 0) + addedPlays.clamp(0, 10000),
      };
    }

    return result;
  }

  /// Summarizes [rawBuckets] over [period] relative to [now]'s local calendar
  /// day (`day` = today, `week` = last 7 days, `month` = last 30 days).
  static ListeningStatsSummary summarize(
    Map<dynamic, dynamic>? rawBuckets,
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    if (rawBuckets == null || rawBuckets.isEmpty) {
      return ListeningStatsSummary(
        period: period,
        listeningDuration: Duration.zero,
        plays: 0,
      );
    }

    final ts = (now ?? DateTime.now()).toLocal();
    final today = DateTime(ts.year, ts.month, ts.day);
    final windowDays = switch (period) {
      ListeningStatsPeriod.day => 1,
      ListeningStatsPeriod.week => 7,
      ListeningStatsPeriod.month => 30,
    };
    final startDay = today.subtract(Duration(days: windowDays - 1));

    var totalSeconds = 0;
    var totalPlays = 0;
    for (final entry in rawBuckets.entries) {
      final parsedDate = _parseDayKey(entry.key.toString());
      if (parsedDate == null) continue;
      if (parsedDate.isBefore(startDay) || parsedDate.isAfter(today)) continue;
      final val = entry.value;
      if (val is Map) {
        totalSeconds += ((val['seconds'] as num?)?.toInt() ?? 0).clamp(
          0,
          864000,
        );
        totalPlays += ((val['plays'] as num?)?.toInt() ?? 0).clamp(0, 100000);
      }
    }

    return ListeningStatsSummary(
      period: period,
      listeningDuration: Duration(seconds: totalSeconds),
      plays: totalPlays,
    );
  }

  /// Derives deduplicated recently played albums in playback recency order.
  static List<RecentAlbumEntry> deriveRecentAlbums(
    List<SongModel> recentlyPlayedSongs, {
    int limit = 20,
  }) {
    final seenKeys = <String>{};
    final albums = <RecentAlbumEntry>[];
    for (final song in recentlyPlayedSongs) {
      final albumName = (song.album ?? '').trim();
      if (albumName.isEmpty || albumName.toLowerCase() == '<unknown>') continue;
      final albumId = song.albumId ?? 0;
      final identity = albumId > 0
          ? 'id:$albumId'
          : 'name:${albumName.toLowerCase()}';
      if (!seenKeys.add(identity)) continue;
      albums.add(
        RecentAlbumEntry(
          albumId: albumId,
          albumName: albumName,
          artistName: song.artist ?? '',
          representativeSong: song,
        ),
      );
      if (albums.length >= limit) break;
    }
    return albums;
  }

  static DateTime? _parseDayKey(String raw) {
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    return DateTime(y, m, d);
  }
}
