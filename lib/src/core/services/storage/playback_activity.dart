/// Signature for persisting qualified plays and listening duration atomically.
typedef PersistPlaybackActivity = Future<void> Function({
  required String activityId,
  required String songId,
  required int addedSeconds,
  required int addedPlays,
  required DateTime now,
});

/// A buffered playback activity delta awaiting durable persistence.
class PlaybackActivity {
  const PlaybackActivity({
    required this.id,
    required this.songId,
    required this.seconds,
    required this.plays,
    required this.now,
  });

  final String id;
  final String songId;
  final int seconds;
  final int plays;
  final DateTime now;
}
