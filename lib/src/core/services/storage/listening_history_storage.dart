import 'dart:math' as math;

import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';

class ListeningHistoryStorage {
  const ListeningHistoryStorage(this.storage);

  final AppStorage storage;

  Map<dynamic, dynamic>? get daily =>
      storage.getNullable<Map<dynamic, dynamic>>(HiveBox.listeningStatsKey);

  Map<dynamic, dynamic>? get dailySongPlays =>
      storage.getNullable<Map<dynamic, dynamic>>(HiveBox.dailySongPlaysKey);

  ({int seconds, int plays}) lifetime({DateTime? now}) {
    final storedSeconds = storage.getNullable<int>(
      HiveBox.lifetimeListeningSecondsKey,
    );
    final storedPlays = storage.getNullable<int>(
      HiveBox.lifetimeListeningPlaysKey,
    );
    if (storedSeconds != null && storedPlays != null) {
      return (seconds: storedSeconds, plays: storedPlays);
    }
    final retained = ListeningStatsTracker.summarize(
      daily,
      ListeningStatsPeriod.allTime,
      now: now,
    );
    final counts = storedPlays == null
        ? storage.getNullable<Map<dynamic, dynamic>>(HiveBox.playCountsKey)
        : null;
    final trackPlays = counts?.values.whereType<num>().fold<int>(
      0,
      (sum, count) => count.isFinite && count > 0 ? sum + count.toInt() : sum,
    );
    return (
      seconds: storedSeconds ?? retained.listeningDuration.inSeconds,
      plays: storedPlays ?? math.max(retained.plays, trackPlays ?? 0),
    );
  }

  /// Older retried activities must not evict already recorded newer days.
  DateTime retentionDay(DateTime timestamp) {
    var newest = ListeningStatsTracker.calendarDay(timestamp);
    final today = ListeningStatsTracker.calendarDay(DateTime.now());
    for (final raw in [daily, dailySongPlays]) {
      if (raw == null) continue;
      for (final key in raw.keys.whereType<String>()) {
        final day = ListeningStatsTracker.parseDayKey(key);
        if (day != null && day.isAfter(newest) && !day.isAfter(today)) {
          newest = day;
        }
      }
    }
    return newest;
  }
}
