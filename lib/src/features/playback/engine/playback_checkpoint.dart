import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/media/models/media_models.dart';

/// Stores the existing queue and position wire format and resolves its resume point.
class PlaybackCheckpoint {
  const PlaybackCheckpoint(this._storage);

  final AppStorage _storage;

  Future<void> saveQueue(List<SongModel> songs) => _storage.setValue(
    HiveBox.lastPlayedPlaylistKey,
    songs.map((song) => song.getMap).toList(),
  );

  List<SongModel> readQueue() {
    return _storage
        .getValue<List<dynamic>>(
          HiveBox.lastPlayedPlaylistKey,
          defaultValue: const <dynamic>[],
        )
        .whereType<Map<dynamic, dynamic>>()
        .map(SongModel.new)
        .toList();
  }

  Map<Object?, Object?>? _readSnapshot() {
    final raw = _storage.getNullable<Object>(HiveBox.lastPlayedCheckpointKey);
    return raw is Map<Object?, Object?> ? raw : null;
  }

  String? get savedTrackId {
    final snapshot = _readSnapshot();
    final trackId = snapshot?['trackId'];
    if (trackId is String) return trackId;
    return _storage.getNullable<String>(HiveBox.lastPlayedTrackIdKey);
  }

  int? get _snapshotPositionMs {
    final value = _readSnapshot()?['positionMs'];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return _storage.getNullable<int>(HiveBox.lastPlayedPositionMsKey);
  }

  Future<void> saveCheckpoint({
    String? trackId,
    required bool includeTrack,
    required Duration position,
  }) {
    final resolvedTrackId = includeTrack ? trackId : savedTrackId;
    return _storage.setValue(HiveBox.lastPlayedCheckpointKey, {
      'trackId': resolvedTrackId,
      'positionMs': position.inMilliseconds,
    });
  }

  Future<void> saveTrack(String id) => saveCheckpoint(
    trackId: id,
    includeTrack: true,
    position: Duration(milliseconds: _snapshotPositionMs ?? 0),
  );

  Future<void> savePosition(Duration position) =>
      saveCheckpoint(includeTrack: false, position: position);

  Duration resumePosition(SongModel song, String? savedTrackId) {
    if (savedTrackId != null &&
        savedTrackId.isNotEmpty &&
        song.id.toString() != savedTrackId) {
      return Duration.zero;
    }

    final milliseconds = _snapshotPositionMs ?? 0;
    final duration = song.duration ?? 0;
    final maxMilliseconds = duration > 0
        ? duration
        : const Duration(days: 1).inMilliseconds;
    return Duration(milliseconds: milliseconds.clamp(0, maxMilliseconds));
  }
}
