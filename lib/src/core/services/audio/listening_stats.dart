import 'package:meloplay/src/core/media/album_grouper.dart';
import 'package:meloplay/src/core/media/media_library.dart';

final Stopwatch _defaultStatsStopwatch = Stopwatch()..start();

Duration _defaultStatsMonotonicNow() => _defaultStatsStopwatch.elapsed;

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

/// Daily listening breakdown entry for a single local calendar day.
class DailyListeningEntry {
  const DailyListeningEntry({
    required this.date,
    required this.dayKey,
    required this.seconds,
    required this.plays,
  });

  final DateTime date;
  final String dayKey;
  final int seconds;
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

/// Tracks real active listening monotonic seconds without fabricating time
/// from raw seek jumps, buffering, or wall-clock changes, and summarizes
/// bounded daily buckets (`YYYY-MM-DD -> {seconds, plays}`) stored locally in Hive.
class ListeningStatsTracker {
  ListeningStatsTracker({Duration Function()? monotonicNow})
    : _monotonicNow = monotonicNow ?? _defaultStatsMonotonicNow;

  static const int maxRetainedDays = 90;
  static const int maxTickSeconds = 5;

  /// Accounts for 25-hour local fall-back DST days.
  static const int maxSecondsPerDay = 90000;
  static const int maxPlaysPerDay = 10000;
  static final RegExp _dayKeyPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final Duration Function() _monotonicNow;

  Duration? _activeSegmentStartElapsed;
  int _pendingMs = 0;

  /// Records a playback state tick. Accumulates millisecond deltas from the
  /// monotonic clock so frequent 200ms `positionStream` updates add up
  /// accurately and wall-clock jumps cannot inflate or erase elapsed time.
  /// Returns whole seconds ready to flush (when [flush] is true, paused, or
  /// >= 15s accumulated).
  int recordTick({required bool isPlaying, DateTime? now, bool flush = false}) {
    final elapsedNow = now != null
        ? Duration(milliseconds: now.millisecondsSinceEpoch)
        : _monotonicNow();
    final prev = _activeSegmentStartElapsed;
    if (prev != null) {
      final deltaMs = (elapsedNow - prev).inMilliseconds;
      if (deltaMs > 0 && deltaMs <= maxTickSeconds * 1000) {
        _pendingMs += deltaMs;
      }
    }
    _activeSegmentStartElapsed = isPlaying ? elapsedNow : null;

    final wholeSeconds = _pendingMs ~/ 1000;
    if (wholeSeconds > 0 && (flush || !isPlaying || wholeSeconds >= 15)) {
      _pendingMs %= 1000;
      return wholeSeconds;
    }
    return 0;
  }

  /// Resets in-memory session state (e.g. on queue clear or stop).
  void reset() {
    _activeSegmentStartElapsed = null;
    _pendingMs = 0;
  }

  /// Normalizes [date] to local midnight calendar date without time-of-day.
  static DateTime calendarDay(DateTime date) {
    final local = date.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Subtracts [days] using calendar-day arithmetic (DST-safe).
  static DateTime subtractCalendarDays(DateTime day, int days) {
    return DateTime(day.year, day.month, day.day - days);
  }

  /// Formats [date] as local calendar day `YYYY-MM-DD`.
  static String dayKey(DateTime date) {
    final local = date.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parses a strict `YYYY-MM-DD` key, rejecting normalized overflow dates
  /// (e.g. `2026-02-30`) and malformed formats.
  static DateTime? parseDayKey(String raw) {
    if (!_dayKeyPattern.hasMatch(raw)) return null;
    final parts = raw.split('-');
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    if (m < 1 || m > 12 || d < 1 || d > 31) return null;
    final parsed = DateTime(y, m, d);
    if (parsed.year != y || parsed.month != m || parsed.day != d) {
      return null;
    }
    return parsed;
  }

  /// Merges [addedSeconds] and [addedPlays] into [rawBuckets] for [now]'s local
  /// calendar day (splitting [addedSeconds] across local midnight if the
  /// interval spanned midnight), rejects invalid/future buckets, and prunes
  /// buckets older than [maxRetainedDays].
  static Map<String, Map<String, int>> recordIntoBuckets(
    Map<dynamic, dynamic>? rawBuckets, {
    int addedSeconds = 0,
    int addedPlays = 0,
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).toLocal();
    final today = DateTime(ts.year, ts.month, ts.day);
    final cutoff = subtractCalendarDays(today, maxRetainedDays - 1);

    final result = <String, Map<String, int>>{};
    if (rawBuckets != null) {
      for (final entry in rawBuckets.entries) {
        final key = entry.key.toString();
        final parsedDate = parseDayKey(key);
        if (parsedDate == null ||
            parsedDate.isBefore(cutoff) ||
            parsedDate.isAfter(today)) {
          continue;
        }
        final val = entry.value;
        if (val is Map) {
          final rawSec = val['seconds'];
          final rawPlays = val['plays'];
          final sec = rawSec is num && rawSec.isFinite ? rawSec.toInt() : -1;
          final plays = rawPlays is num && rawPlays.isFinite
              ? rawPlays.toInt()
              : -1;
          if (sec >= 0 && plays >= 0) {
            result[key] = {
              'seconds': sec.clamp(0, maxSecondsPerDay),
              'plays': plays.clamp(0, maxPlaysPerDay),
            };
          }
        }
      }
    }

    final clampedSeconds = addedSeconds.clamp(0, maxSecondsPerDay);
    if (clampedSeconds > 0) {
      final startTs = ts.subtract(Duration(seconds: clampedSeconds));
      final startDay = DateTime(startTs.year, startTs.month, startTs.day);
      if (startDay == today) {
        _addToBucket(result, dayKey(today), seconds: clampedSeconds);
      } else {
        var cursor = startDay;
        var remaining = clampedSeconds;
        while (!cursor.isAfter(today) && remaining > 0) {
          final nextDay = DateTime(cursor.year, cursor.month, cursor.day + 1);
          final segStart = startTs.isAfter(cursor) ? startTs : cursor;
          final segEnd = ts.isBefore(nextDay) ? ts : nextDay;
          final segSeconds = segEnd.difference(segStart).inSeconds;
          if (segSeconds > 0 && !cursor.isBefore(cutoff)) {
            final applied = segSeconds.clamp(0, remaining);
            _addToBucket(result, dayKey(cursor), seconds: applied);
            remaining -= applied;
          }
          cursor = nextDay;
        }
        if (remaining > 0) {
          _addToBucket(result, dayKey(today), seconds: remaining);
        }
      }
    }

    final clampedPlays = addedPlays.clamp(0, maxPlaysPerDay);
    if (clampedPlays > 0) {
      _addToBucket(result, dayKey(today), plays: clampedPlays);
    }

    return result;
  }

  static void _addToBucket(
    Map<String, Map<String, int>> result,
    String key, {
    int seconds = 0,
    int plays = 0,
  }) {
    final current = result[key] ?? {'seconds': 0, 'plays': 0};
    result[key] = {
      'seconds': ((current['seconds'] ?? 0) + seconds).clamp(
        0,
        maxSecondsPerDay,
      ),
      'plays': ((current['plays'] ?? 0) + plays).clamp(0, maxPlaysPerDay),
    };
  }

  /// Summarizes [rawBuckets] over [period] relative to [now]'s local calendar
  /// day (`day` = today, `week` = last 7 calendar days, `month` = last 30
  /// calendar days).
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
    final startDay = subtractCalendarDays(today, windowDays - 1);

    var totalSeconds = 0;
    var totalPlays = 0;
    for (final entry in rawBuckets.entries) {
      final parsedDate = parseDayKey(entry.key.toString());
      if (parsedDate == null) continue;
      if (parsedDate.isBefore(startDay) || parsedDate.isAfter(today)) continue;
      final val = entry.value;
      if (val is Map) {
        final rawSec = val['seconds'];
        final rawPlays = val['plays'];
        if (rawSec is num && rawSec.isFinite && rawSec >= 0) {
          totalSeconds += rawSec.toInt().clamp(0, maxSecondsPerDay);
        }
        if (rawPlays is num && rawPlays.isFinite && rawPlays >= 0) {
          totalPlays += rawPlays.toInt().clamp(0, maxPlaysPerDay);
        }
      }
    }

    return ListeningStatsSummary(
      period: period,
      listeningDuration: Duration(seconds: totalSeconds),
      plays: totalPlays,
    );
  }

  /// Returns a chronological, zero-filled daily series for [period] ending on
  /// [now]'s local calendar day.
  static List<DailyListeningEntry> dailySeries(
    Map<dynamic, dynamic>? rawBuckets,
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    final ts = (now ?? DateTime.now()).toLocal();
    final today = DateTime(ts.year, ts.month, ts.day);
    final windowDays = switch (period) {
      ListeningStatsPeriod.day => 1,
      ListeningStatsPeriod.week => 7,
      ListeningStatsPeriod.month => 30,
    };
    final startDay = subtractCalendarDays(today, windowDays - 1);

    final validByKey = <String, ({int seconds, int plays})>{};
    if (rawBuckets != null) {
      for (final entry in rawBuckets.entries) {
        final key = entry.key.toString();
        final parsed = parseDayKey(key);
        if (parsed == null ||
            parsed.isBefore(startDay) ||
            parsed.isAfter(today)) {
          continue;
        }
        final val = entry.value;
        if (val is Map) {
          final rawSec = val['seconds'];
          final rawPlays = val['plays'];
          final sec = rawSec is num && rawSec.isFinite && rawSec >= 0
              ? rawSec.toInt().clamp(0, maxSecondsPerDay)
              : 0;
          final plays = rawPlays is num && rawPlays.isFinite && rawPlays >= 0
              ? rawPlays.toInt().clamp(0, maxPlaysPerDay)
              : 0;
          validByKey[key] = (seconds: sec, plays: plays);
        }
      }
    }

    final series = <DailyListeningEntry>[];
    for (var i = 0; i < windowDays; i++) {
      final date = DateTime(startDay.year, startDay.month, startDay.day + i);
      final key = dayKey(date);
      final bucket = validByKey[key];
      series.add(
        DailyListeningEntry(
          date: date,
          dayKey: key,
          seconds: bucket?.seconds ?? 0,
          plays: bucket?.plays ?? 0,
        ),
      );
    }
    return series;
  }

  /// Derives deduplicated recently played albums in playback recency order,
  /// using [AlbumGrouper] so album artist, compilations, and same-title
  /// collisions match Library and Search consistently.
  static List<RecentAlbumEntry> deriveRecentAlbums(
    List<SongModel> recentlyPlayedSongs, {
    int limit = 20,
  }) {
    if (recentlyPlayedSongs.isEmpty) return const [];
    final grouped = AlbumGrouper.group(recentlyPlayedSongs);
    final groupBySongId = <int, GroupedAlbum>{};
    for (final g in grouped) {
      for (final s in g.songs) {
        groupBySongId[s.id] = g;
      }
    }

    final seenKeys = <String>{};
    final albums = <RecentAlbumEntry>[];
    for (final song in recentlyPlayedSongs) {
      final albumName = (song.album ?? '').trim();
      if (albumName.isEmpty || albumName.toLowerCase() == '<unknown>') continue;
      final group = groupBySongId[song.id];
      final key =
          group?.groupKey ?? '${albumName.toLowerCase()}|${song.albumId ?? 0}';
      if (!seenKeys.add(key)) continue;
      albums.add(
        RecentAlbumEntry(
          albumId: group?.album.id ?? (song.albumId ?? 0),
          albumName: group?.album.album ?? albumName,
          artistName: group?.album.artist ?? (song.artist ?? ''),
          representativeSong: song,
        ),
      );
      if (albums.length >= limit) break;
    }
    return albums;
  }
}
