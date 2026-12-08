// lib/src/data/services/playlist_db_service.dart
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class PlaylistDB {
  Box<dynamic>? _playlistsBox;
  Box<dynamic>? _playlistSongsBox;
  Future<List<SongModel>> Function() _querySongs = () =>
      MediaLibrary().querySongs();

  static final PlaylistDB _instance = PlaylistDB._internal();
  factory PlaylistDB() => _instance;
  PlaylistDB._internal();

  @visibleForTesting
  PlaylistDB.forTesting({
    required Box<dynamic> playlistsBox,
    required Box<dynamic> playlistSongsBox,
    Future<List<SongModel>> Function()? querySongs,
  }) : _playlistsBox = playlistsBox,
       _playlistSongsBox = playlistSongsBox,
       _querySongs = querySongs ?? (() async => const <SongModel>[]);

  bool get isInitialized => _playlistsBox != null && _playlistSongsBox != null;

  Future<void> init() async {
    if (isInitialized) return;

    await Hive.initFlutter();
    _playlistsBox = await Hive.openBox(HiveBox.playlistsBox);
    _playlistSongsBox = await Hive.openBox(HiveBox.playlistSongsBox);

    // Initialize counter if not exists
    if (_playlistsBox!.get(HiveBox.counterKey) == null) {
      await _playlistsBox!.put(HiveBox.counterKey, 0);
    }
  }

  Box<dynamic> get _playlistsBoxInstance {
    if (_playlistsBox == null) {
      throw Exception('PlaylistDBService not initialized. Call init() first.');
    }
    return _playlistsBox!;
  }

  Box<dynamic> get _playlistSongsBoxInstance {
    if (_playlistSongsBox == null) {
      throw Exception('PlaylistDBService not initialized. Call init() first.');
    }
    return _playlistSongsBox!;
  }

  Future<int> _getNextId() async {
    final counter = _playlistsBoxInstance.get(HiveBox.counterKey) as int;
    final nextId = counter + 1;
    await _playlistsBoxInstance.put(HiveBox.counterKey, nextId);
    return nextId;
  }

  // Playlist CRUD
  Future<List<Playlist>> getPlaylists() async {
    try {
      final playlists = <Playlist>[];
      for (final key in _playlistsBoxInstance.keys) {
        if (key is! int) continue;
        final data = _playlistsBoxInstance.get(key);
        if (data is Map) {
          playlists.add(
            Playlist(
              id: key,
              playlist: (data['name'] as String?) ?? 'Playlist',
              numOfSongs: (data['songCount'] as int?) ?? 0,
            ),
          );
        }
      }

      // Sort by creation date (newest first)
      playlists.sort((a, b) => b.id.compareTo(a.id));
      return playlists;
    } catch (e) {
      return [];
    }
  }

  Future<int> createPlaylist(String name) async {
    try {
      final id = await _getNextId();
      await _playlistsBoxInstance.put(id, {
        'name': name,
        'songCount': 0,
        'createdAt': DateTime.now().toIso8601String(),
      });
      return id;
    } catch (e) {
      rethrow;
    }
  }

  Future<void> renamePlaylist(int id, String newName) async {
    try {
      final data = _playlistsBoxInstance.get(id);
      if (data is Map) {
        data['name'] = newName;
        await _playlistsBoxInstance.put(id, data);
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deletePlaylist(int id) async {
    try {
      await _playlistsBoxInstance.delete(id);
      await _playlistSongsBoxInstance.delete(id.toString());
    } catch (e) {
      rethrow;
    }
  }

  /// Returns the stored song IDs for [playlistId] in saved order without
  /// querying MediaStore or mutating storage.
  List<int> getStoredSongIds(int playlistId) => _readSongIds(playlistId);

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

  // Playlist Songs CRUD — strictly side-effect free (never prunes unavailable
  // tracks on read so unmounted SD cards, scan filters, or transient permission
  // issues cannot erase playlist membership).
  Future<List<SongModel>> getPlaylistSongs(
    int playlistId, {
    bool rethrowErrors = false,
  }) async {
    final availability = await getPlaylistAvailability(
      playlistId,
      rethrowErrors: rethrowErrors,
    );
    return availability.songs;
  }

  List<int> _readSongIds(int playlistId) {
    final raw = _playlistSongsBoxInstance.get(
      playlistId.toString(),
      defaultValue: <int>[],
    );
    if (raw is List) {
      return List<int>.from(raw);
    }
    return <int>[];
  }

  Future<void> addToPlaylist(int playlistId, SongModel song) async {
    try {
      final key = playlistId.toString();
      final songIds = _readSongIds(playlistId);

      if (!songIds.contains(song.id)) {
        songIds.add(song.id);
        await _playlistSongsBoxInstance.put(key, songIds);
        await _updatePlaylistSongCount(playlistId);
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> addMultipleToPlaylist(
    int playlistId,
    List<SongModel> songs,
  ) async {
    try {
      final key = playlistId.toString();
      final songIds = _readSongIds(playlistId);
      bool hasChanges = false;

      for (final song in songs) {
        if (!songIds.contains(song.id)) {
          songIds.add(song.id);
          hasChanges = true;
        }
      }

      if (hasChanges) {
        await _playlistSongsBoxInstance.put(key, songIds);
        await _updatePlaylistSongCount(playlistId);
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> removeFromPlaylist(int playlistId, int songId) async {
    try {
      final key = playlistId.toString();
      final songIds = _readSongIds(playlistId);

      if (songIds.remove(songId)) {
        await _playlistSongsBoxInstance.put(key, songIds);
        await _updatePlaylistSongCount(playlistId);
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> removeMultipleFromPlaylist(
    int playlistId,
    List<int> songIds,
  ) async {
    try {
      final key = playlistId.toString();
      final currentSongIds = _readSongIds(playlistId);
      bool hasChanges = false;

      for (final songId in songIds) {
        if (currentSongIds.remove(songId)) {
          hasChanges = true;
        }
      }

      if (hasChanges) {
        await _playlistSongsBoxInstance.put(key, currentSongIds);
        await _updatePlaylistSongCount(playlistId);
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<void> clearPlaylist(int playlistId) async {
    try {
      final key = playlistId.toString();
      await _playlistSongsBoxInstance.put(key, <int>[]);
      await _updatePlaylistSongCount(playlistId);
    } catch (e) {
      rethrow;
    }
  }

  Future<void> _updatePlaylistSongCount(int playlistId) async {
    try {
      final key = playlistId.toString();
      final songIds = _playlistSongsBoxInstance.get(key, defaultValue: <int>[]);
      final data = _playlistsBoxInstance.get(playlistId);

      if (data is Map) {
        data['songCount'] = (songIds as List).length;
        await _playlistsBoxInstance.put(playlistId, data);
      }
    } catch (e) {
      rethrow;
    }
  }

  Future<bool> isSongInPlaylist(int playlistId, int songId) async {
    try {
      final key = playlistId.toString();
      final songIds = _playlistSongsBoxInstance.get(key, defaultValue: <int>[]);
      return (songIds as List).contains(songId);
    } catch (e) {
      return false;
    }
  }

  Future<int> getPlaylistSongCount(int playlistId) async {
    try {
      final key = playlistId.toString();
      final songIds = _playlistSongsBoxInstance.get(key, defaultValue: <int>[]);
      return (songIds as List).length;
    } catch (e) {
      return 0;
    }
  }

  Future<Map<String, dynamic>?> getPlaylistDetails(int playlistId) async {
    try {
      final raw = _playlistsBoxInstance.get(playlistId);
      return raw is Map ? Map<String, dynamic>.from(raw) : null;
    } catch (e) {
      return null;
    }
  }

  // Utility method to remove a deleted song from every playlist
  Future<void> removeSongFromAllPlaylists(int songId) async {
    try {
      final playlists = await getPlaylists();
      for (final playlist in playlists) {
        await removeFromPlaylist(playlist.id, songId);
      }
    } catch (e) {
      rethrow;
    }
  }

  // Utility method to reset all data (for debugging)
  Future<void> resetAllData() async {
    try {
      await _playlistsBoxInstance.clear();
      await _playlistSongsBoxInstance.clear();
      await _playlistsBoxInstance.put(HiveBox.counterKey, 0);
    } catch (e) {
      rethrow;
    }
  }
}
