import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';

/// Side-effect-free playlist records and MediaStore availability queries.
class PlaylistQueries {
  const PlaylistQueries(this._records, this._readSongIds, this._querySongs);

  final Box<dynamic> Function() _records;
  final List<int> Function(int) _readSongIds;
  final Future<List<SongModel>> Function() _querySongs;

  Future<List<Playlist>> getPlaylists() async {
    final playlists = <Playlist>[];
    for (final key in _records().keys) {
      if (key is! int) continue;
      final data = _records().get(key);
      if (data is Map) {
        try {
          final isSmart = data['isSmart'] == true;
          final rawSmart = data['smartDefinition'];
          final smartDef = (isSmart && rawSmart is Map)
              ? SmartPlaylistDefinition.fromJson(rawSmart)
              : null;
          playlists.add(
            Playlist(
              id: key,
              playlist: (data['name'] as String?) ?? '',
              numOfSongs: isSmart ? 0 : _readSongIds(key).length,
              description: (data['description'] as String?) ?? '',
              coverPath: data['coverPath'] as String?,
              isPinned: data['isPinned'] == true,
              pinOrder: (data['pinOrder'] as num?)?.toInt() ?? 0,
              isSmart: isSmart,
              smartDefinition: smartDef,
            ),
          );
        } catch (_) {
          // Skip a single malformed record instead of hiding every playlist.
          continue;
        }
      }
    }

    // Sort by creation date (newest first)
    playlists.sort((a, b) => b.id.compareTo(a.id));
    return playlists;
  }

  Future<List<Playlist>> getPinnedPlaylists() async {
    final all = await getPlaylists();
    final pinned = all.where((p) => p.isPinned).toList()
      ..sort((a, b) {
        final cmp = a.pinOrder.compareTo(b.pinOrder);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    return pinned;
  }

  /// Resolves available songs in saved order alongside the count of currently
  /// unavailable/offline track IDs. Side-effect free: never prunes references
  /// on read.
  Future<({List<SongModel> songs, int missingCount, List<int> allIds})>
  getPlaylistAvailability(int playlistId, {bool rethrowErrors = false}) async {
    try {
      final songIds = _readSongIds(playlistId);
      if (songIds.isEmpty) {
        return (
          songs: const <SongModel>[],
          missingCount: 0,
          allIds: const <int>[],
        );
      }

      final allSongs = await _querySongs();
      final songsById = <int, SongModel>{
        for (final song in allSongs) song.id: song,
      };
      final songs = <SongModel>[];
      var missingCount = 0;
      for (final rawId in songIds) {
        final song = songsById[rawId];
        if (song != null) {
          songs.add(song);
        } else {
          missingCount++;
        }
      }
      return (songs: songs, missingCount: missingCount, allIds: songIds);
    } catch (e) {
      if (rethrowErrors) rethrow;
      return (
        songs: const <SongModel>[],
        missingCount: 0,
        allIds: const <int>[],
      );
    }
  }
}
