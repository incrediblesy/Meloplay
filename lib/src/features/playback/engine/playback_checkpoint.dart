import 'dart:io';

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
    final songs = _storage
        .getValue<List<dynamic>>(
          HiveBox.lastPlayedPlaylistKey,
          defaultValue: const <dynamic>[],
        )
        .whereType<Map<dynamic, dynamic>>()
        .map(SongModel.new);
    return songs.where(_isAvailable).toList();
  }

  bool _isAvailable(SongModel song) =>
      !Platform.isAndroid ||
      (song.data.isNotEmpty && File(song.data).existsSync());

  String? get savedTrackId =>
      _storage.getNullable<String>(HiveBox.lastPlayedTrackIdKey);

  Future<void> saveTrack(String id) =>
      _storage.setValue(HiveBox.lastPlayedTrackIdKey, id);

  Future<void> savePosition(Duration position) => _storage.setValue(
    HiveBox.lastPlayedPositionMsKey,
    position.inMilliseconds,
  );

  Duration resumePosition(SongModel song, String? savedTrackId) {
    if (savedTrackId != null &&
        savedTrackId.isNotEmpty &&
        song.id.toString() != savedTrackId) {
      return Duration.zero;
    }

    final milliseconds = _storage.getValue<int>(
      HiveBox.lastPlayedPositionMsKey,
      defaultValue: 0,
    );
    final duration = song.duration ?? 0;
    final maxMilliseconds = duration > 0
        ? duration
        : const Duration(days: 1).inMilliseconds;
    return Duration(milliseconds: milliseconds.clamp(0, maxMilliseconds));
  }
}
