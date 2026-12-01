import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
import 'package:meloplay/src/core/services/playlist_db.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class SongRepository {
  SongRepository({
    required this._storage,
    required this._audioQuery,
    required this._playlistDb,
  });

  static const int maxRecentlyPlayed = 50;
  static const MethodChannel _mediaStoreChannel = MethodChannel(
    'com.sy.meloplay/media_store',
  );

  final AppStorage _storage;
  final OnAudioQuery _audioQuery;
  final PlaylistDB _playlistDb;
  final StreamController<Set<String>> _favoritesController =
      StreamController<Set<String>>.broadcast();

  Stream<Set<String>> get favoritesStream => _favoritesController.stream;

  // ==================== FAVORITES ====================

  Future<void> toggleFavorite(String songId) async {
    final favorites = _getFavoriteIds();

    if (favorites.contains(songId)) {
      favorites.remove(songId);
    } else {
      favorites.add(songId);
    }

    await _storage.setValue(HiveBox.favoriteSongsKey, favorites);
    _favoritesController.add(favorites.toSet());
  }

  Future<void> addToFavorites(String songId) async {
    final favorites = _getFavoriteIds();
    if (!favorites.contains(songId)) {
      favorites.add(songId);
      await _storage.setValue(HiveBox.favoriteSongsKey, favorites);
      _favoritesController.add(favorites.toSet());
    }
  }

  Future<void> removeFromFavorites(String songId) async {
    final favorites = _getFavoriteIds();
    if (favorites.remove(songId)) {
      await _storage.setValue(HiveBox.favoriteSongsKey, favorites);
      _favoritesController.add(favorites.toSet());
    }
  }

  bool isFavorite(String songId) {
    return _getFavoriteIds().contains(songId);
  }

  Future<List<SongModel>> getFavoriteSongs() async {
    final favoriteIds = _getFavoriteIds();
    if (favoriteIds.isEmpty) return [];

    final allSongs = await _getAllSongs();
    return allSongs
        .where((song) => favoriteIds.contains(song.id.toString()))
        .toList();
  }

  // ==================== RECENTLY PLAYED ====================

  Future<void> addToRecentlyPlayed(String songId) async {
    final recents = _getRecentIds();

    recents.remove(songId);
    recents.insert(0, songId);

    if (recents.length > maxRecentlyPlayed) {
      recents.removeRange(maxRecentlyPlayed, recents.length);
    }

    await _storage.setValue(HiveBox.recentlyPlayedSongsKey, recents);
  }

  Future<List<SongModel>> getRecentlyPlayedSongs() async {
    final recentIds = _getRecentIds();
    if (recentIds.isEmpty) return [];

    final allSongs = await _getAllSongs();
    final songs = allSongs
        .where((song) => recentIds.contains(song.id.toString()))
        .toList();

    songs.sort((a, b) {
      final indexA = recentIds.indexOf(a.id.toString());
      final indexB = recentIds.indexOf(b.id.toString());
      return indexA.compareTo(indexB);
    });

    return songs;
  }

  Future<SongModel?> getLastPlayedSong() async {
    final recents = await getRecentlyPlayedSongs();
    return recents.isNotEmpty ? recents.first : null;
  }

  Future<void> clearRecentlyPlayed() async {
    await _storage.setValue(HiveBox.recentlyPlayedSongsKey, <String>[]);
  }

  // ==================== PLAY COUNTS / MOST PLAYED ====================

  Map<String, int> _getPlayCountsMap() {
    final raw = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.playCountsKey,
    );
    if (raw == null) return {};
    return {
      for (final entry in raw.entries)
        entry.key.toString(): (entry.value as num?)?.toInt() ?? 0,
    };
  }

  Future<void> incrementPlayCount(String songId) async {
    final counts = _getPlayCountsMap();
    counts[songId] = (counts[songId] ?? 0) + 1;
    await _storage.setValue(HiveBox.playCountsKey, counts);
  }

  int getPlayCount(String songId) => _getPlayCountsMap()[songId] ?? 0;

  int getTotalPlays() {
    final counts = _getPlayCountsMap();
    return counts.values.fold<int>(0, (sum, c) => sum + c);
  }

  int getTotalPlaysForSongs(List<SongModel> songs) {
    final counts = _getPlayCountsMap();
    return songs.fold<int>(
      0,
      (sum, song) => sum + (counts[song.id.toString()] ?? 0),
    );
  }

  Future<List<SongModel>> getMostPlayedSongs({int limit = 50}) async {
    final counts = _getPlayCountsMap();
    if (counts.isEmpty) return [];

    final allSongs = await _getAllSongs();
    final played = allSongs
        .where((song) => (counts[song.id.toString()] ?? 0) > 0)
        .toList();

    played.sort((a, b) {
      final countA = counts[a.id.toString()] ?? 0;
      final countB = counts[b.id.toString()] ?? 0;
      return countB.compareTo(countA);
    });

    return played.length > limit ? played.sublist(0, limit) : played;
  }

  // ==================== DELETE SONG ====================

  /// Deletes the audio file from device storage (using MediaStore on Android
  /// 10+/11+ Scoped Storage) and cleans up references in favorites, recently
  /// played, play counts, and custom playlists.
  Future<bool> deleteSong(SongModel song) async {
    final songIdStr = song.id.toString();

    if (Platform.isAndroid) {
      try {
        final deleted = await _mediaStoreChannel.invokeMethod<bool>(
          'deleteSong',
          {'id': song.id, 'path': song.data},
        );
        if (deleted != true) {
          return false;
        }
      } on MissingPluginException {
        if (song.data.isNotEmpty) {
          final file = File(song.data);
          if (await file.exists()) {
            await file.delete();
          }
        }
      }
    } else if (song.data.isNotEmpty) {
      final file = File(song.data);
      if (await file.exists()) {
        await file.delete();
      }
    }

    await removeFromFavorites(songIdStr);

    final recents = _getRecentIds();
    if (recents.remove(songIdStr)) {
      await _storage.setValue(HiveBox.recentlyPlayedSongsKey, recents);
    }

    final counts = _getPlayCountsMap();
    if (counts.remove(songIdStr) != null) {
      await _storage.setValue(HiveBox.playCountsKey, counts);
    }

    await _playlistDb.removeSongFromAllPlaylists(song.id);
    return true;
  }

  // ==================== PRIVATE HELPERS ====================

  List<String> _getFavoriteIds() {
    final favorites = _storage.getNullable<List<dynamic>>(
      HiveBox.favoriteSongsKey,
    );
    if (favorites == null) return [];
    return favorites.map((e) => e.toString()).toList();
  }

  List<String> _getRecentIds() {
    final recents = _storage.getNullable<List<dynamic>>(
      HiveBox.recentlyPlayedSongsKey,
    );
    if (recents == null) return [];
    return recents.map((e) => e.toString()).toList();
  }

  Future<List<SongModel>> _getAllSongs() async {
    return await _audioQuery.querySongs(uriType: UriType.EXTERNAL);
  }

  // ==================== UTILITY ====================

  Future<int> getFavoriteCount() async {
    return _getFavoriteIds().length;
  }

  Future<int> getRecentlyPlayedCount() async {
    return _getRecentIds().length;
  }

  Future<void> clearAll() async {
    await _storage.setValue(HiveBox.favoriteSongsKey, <String>[]);
    await _storage.setValue(HiveBox.recentlyPlayedSongsKey, <String>[]);
  }
}
