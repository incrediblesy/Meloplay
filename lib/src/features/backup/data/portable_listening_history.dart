import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';

/// Version 2 listening data. Aggregate totals remain portable even when
/// individual tracks cannot be identified in the destination library.
class PortableListeningHistory {
  const PortableListeningHistory({
    required this.lifetimeSeconds,
    required this.lifetimePlays,
    required this.daily,
    required this.dailySongPlays,
    required this.recentIds,
  });

  static const maxSongEntries = 100000;
  static const maxLifetimeValue = 1000000000000;

  final int lifetimeSeconds;
  final int lifetimePlays;
  final Map<String, Map<String, int>> daily;
  final Map<String, Map<String, int>> dailySongPlays;
  final List<String> recentIds;

  Map<String, Object> toJson() => {
    'lifetimeSeconds': lifetimeSeconds,
    'lifetimePlays': lifetimePlays,
    'daily': daily,
    'dailySongPlays': dailySongPlays,
    'recentIds': recentIds,
  };

  factory PortableListeningHistory.fromJson(Object? raw) {
    if (raw is! Map) throw const FormatException('Invalid listening history');
    final recents = raw['recentIds'];
    if (recents is! List ||
        recents.length > 50 ||
        !recents.every(
          (id) => id is String && id.isNotEmpty && id.length <= 64,
        )) {
      throw const FormatException('Invalid recent track IDs');
    }
    return PortableListeningHistory(
      lifetimeSeconds: _counter(raw['lifetimeSeconds'], maxLifetimeValue),
      lifetimePlays: _counter(raw['lifetimePlays'], maxLifetimeValue),
      daily: _buckets(raw['daily'], trackCounts: false),
      dailySongPlays: _buckets(raw['dailySongPlays'], trackCounts: true),
      recentIds: List<String>.from(recents),
    );
  }

  static int _counter(Object? raw, int max) {
    if (raw is! int || raw < 0 || raw > max) {
      throw const FormatException('Invalid listening counter');
    }
    return raw;
  }

  static Map<String, Map<String, int>> _buckets(
    Object? raw, {
    required bool trackCounts,
  }) {
    if (raw is! Map || raw.length > ListeningStatsTracker.maxRetainedDays) {
      throw const FormatException('Invalid daily listening history');
    }
    var entries = 0;
    final result = <String, Map<String, int>>{};
    for (final entry in raw.entries) {
      final date = entry.key;
      final values = entry.value;
      if (date is! String ||
          ListeningStatsTracker.parseDayKey(date) == null ||
          values is! Map) {
        throw const FormatException('Invalid listening day');
      }
      if (trackCounts) {
        entries += values.length;
        if (entries > maxSongEntries) {
          throw const FormatException('Too many daily track counts');
        }
        result[date] = {
          for (final item in values.entries)
            _trackId(item.key): _counter(
              item.value,
              ListeningStatsTracker.maxPlaysPerDay,
            ),
        };
      } else {
        result[date] = {
          'seconds': _counter(
            values['seconds'],
            ListeningStatsTracker.maxSecondsPerDay,
          ),
          'plays': _counter(
            values['plays'],
            ListeningStatsTracker.maxPlaysPerDay,
          ),
        };
      }
    }
    return result;
  }

  static String _trackId(Object? raw) {
    if (raw is! String || raw.isEmpty || raw.length > 64) {
      throw const FormatException('Invalid daily track ID');
    }
    return raw;
  }
}
