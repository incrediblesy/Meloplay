import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class SongRepository {
  SongRepository({
    required this._storage,
    required this._audioQuery,
    required this._playlistDb,
    StorageMutationCoordinator? coordinator,
  }) : _coordinator =
           coordinator ??
           (sl.isRegistered<StorageMutationCoordinator>()
               ? sl<StorageMutationCoordinator>()
               : StorageMutationCoordinator());

  static const int maxRecentlyPlayed = 50;

  final AppStorage _storage;
  final MediaLibrary _audioQuery;
  final PlaylistDB _playlistDb;
  final StorageMutationCoordinator _coordinator;
  final StreamController<Set<String>> _favoritesController =
      StreamController<Set<String>>.broadcast();
  final StreamController<void> _statsController =
      StreamController<void>.broadcast();

  Future<T> _runSerializedMutation<T>(Future<T> Function() op) =>
      _coordinator.runExclusive(op);

  Stream<Set<String>> get favoritesStream => _favoritesController.stream;
  Stream<void> get statsStream => _statsController.stream;

  /// Broadcasts a coherent refresh after an external transaction (e.g. backup
  /// restore or startup recovery) commits or rolls back.
  void notifyExternalDataChanged() {
    if (!_favoritesController.isClosed) {
      _favoritesController.add(_getFavoriteIds().toSet());
    }
    if (!_statsController.isClosed) {
      _statsController.add(null);
    }
  }

  // ==================== FAVORITES ====================

  Future<void> toggleFavorite(String songId) =>
      _runSerializedMutation(() async {
        final favorites = _getFavoriteIds();

        if (favorites.contains(songId)) {
          favorites.remove(songId);
        } else {
          favorites.add(songId);
        }

        await _storage.setValue(HiveBox.favoriteSongsKey, favorites);
        _favoritesController.add(favorites.toSet());
      });

  Future<void> addToFavorites(String songId) =>
      _runSerializedMutation(() async {
        final favorites = _getFavoriteIds();
        if (!favorites.contains(songId)) {
          favorites.add(songId);
          await _storage.setValue(HiveBox.favoriteSongsKey, favorites);
          _favoritesController.add(favorites.toSet());
        }
      });

  Future<void> removeFromFavorites(String songId) =>
      _runSerializedMutation(() async {
        final favorites = _getFavoriteIds();
        if (favorites.remove(songId)) {
          await _storage.setValue(HiveBox.favoriteSongsKey, favorites);
          _favoritesController.add(favorites.toSet());
        }
      });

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

  Future<void> addToRecentlyPlayed(String songId) =>
      _runSerializedMutation(() async {
        final recents = _getRecentIds();

        recents.remove(songId);
        recents.insert(0, songId);

        if (recents.length > maxRecentlyPlayed) {
          recents.removeRange(maxRecentlyPlayed, recents.length);
        }

        await _storage.setValue(HiveBox.recentlyPlayedSongsKey, recents);
      });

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

  Future<List<RecentAlbumEntry>> getRecentlyPlayedAlbums({
    int limit = 20,
  }) async {
    final recentSongs = await getRecentlyPlayedSongs();
    return ListeningStatsTracker.deriveRecentAlbums(recentSongs, limit: limit);
  }

  Future<void> clearRecentlyPlayed() => _runSerializedMutation(() async {
    await _storage.setValue(HiveBox.recentlyPlayedSongsKey, <String>[]);
  });

  // ==================== LISTENING STATISTICS ====================

  Future<void> recordListeningActivity({
    int addedSeconds = 0,
    int addedPlays = 0,
    DateTime? now,
  }) => _runSerializedMutation(() async {
    if (addedSeconds <= 0 && addedPlays <= 0) return;
    await _recordListeningActivityUnlocked(
      addedSeconds: addedSeconds,
      addedPlays: addedPlays,
      now: now,
    );
    _statsController.add(null);
  });

  final Set<String> _committedActivityIds = <String>{};
  static const int _maxCommittedActivityIds = 256;

  /// Atomically (under the shared mutation coordinator) updates both the
  /// daily listening stats bucket and, when [addedPlays] > 0, the per-song
  /// play count so counted plays and period totals stay consistent.
  ///
  /// Idempotent when [activityId] is supplied: duplicate retries after a
  /// completed commit are ignored, and if the second write (`playCountsKey`)
  /// fails after the first write (`listeningStatsKey`) succeeds, the first
  /// write is rolled back before rethrowing so retries never duplicate stats.
  Future<void> recordQualifiedPlayAndActivity({
    required String songId,
    int addedSeconds = 0,
    int addedPlays = 0,
    DateTime? now,
    String? activityId,
  }) => _runSerializedMutation(() async {
    if (addedSeconds <= 0 && addedPlays <= 0) return;
    if (activityId != null && _committedActivityIds.contains(activityId)) {
      return;
    }

    final previousStatsRaw = _storage.getNullable<dynamic>(
      HiveBox.listeningStatsKey,
    );
    final previousStatsSnapshot = previousStatsRaw is Map
        ? _deepCopyStatsMap(previousStatsRaw)
        : previousStatsRaw;
    final previousPlayCountsRaw = _storage.getNullable<dynamic>(
      HiveBox.playCountsKey,
    );
    final previousPlayCountsSnapshot = previousPlayCountsRaw is Map
        ? _deepCopyStatsMap(previousPlayCountsRaw)
        : previousPlayCountsRaw;
    final previousDailySongPlaysRaw = _storage.getNullable<dynamic>(
      HiveBox.dailySongPlaysKey,
    );
    final previousDailySongPlaysSnapshot = previousDailySongPlaysRaw is Map
        ? _deepCopyStatsMap(previousDailySongPlaysRaw)
        : previousDailySongPlaysRaw;

    await _recordListeningActivityUnlocked(
      addedSeconds: addedSeconds,
      addedPlays: addedPlays,
      now: now,
    );

    if (addedPlays > 0) {
      try {
        final counts = _getPlayCountsMap();
        counts[songId] = (counts[songId] ?? 0) + addedPlays;
        await _storage.setValue(HiveBox.playCountsKey, counts);

        final rawDailySongPlays = _storage.getNullable<Map<dynamic, dynamic>>(
          HiveBox.dailySongPlaysKey,
        );
        final updatedDailySongPlays =
            ListeningStatsTracker.recordSongPlaysIntoDailyBuckets(
              rawDailySongPlays,
              songId: songId,
              addedPlays: addedPlays,
              now: now,
            );
        await _storage.setValue(
          HiveBox.dailySongPlaysKey,
          updatedDailySongPlays,
        );
      } catch (_) {
        // Roll back all partially written stats keys so a subsequent retry
        // never duplicates seconds or plays.
        if (previousStatsSnapshot == null) {
          await _storage.deleteValue(HiveBox.listeningStatsKey);
        } else {
          await _storage.setValue(
            HiveBox.listeningStatsKey,
            previousStatsSnapshot,
          );
        }
        if (previousPlayCountsSnapshot == null) {
          await _storage.deleteValue(HiveBox.playCountsKey);
        } else {
          await _storage.setValue(
            HiveBox.playCountsKey,
            previousPlayCountsSnapshot,
          );
        }
        if (previousDailySongPlaysSnapshot == null) {
          await _storage.deleteValue(HiveBox.dailySongPlaysKey);
        } else {
          await _storage.setValue(
            HiveBox.dailySongPlaysKey,
            previousDailySongPlaysSnapshot,
          );
        }
        rethrow;
      }
    }

    if (activityId != null) {
      if (_committedActivityIds.length >= _maxCommittedActivityIds) {
        _committedActivityIds.remove(_committedActivityIds.first);
      }
      _committedActivityIds.add(activityId);
    }
    _statsController.add(null);
  });

  static Map<String, dynamic> _deepCopyStatsMap(Map<dynamic, dynamic> raw) {
    final copy = <String, dynamic>{};
    raw.forEach((k, v) {
      copy[k.toString()] = v is Map ? _deepCopyStatsMap(v) : v;
    });
    return copy;
  }

  Future<void> _recordListeningActivityUnlocked({
    required int addedSeconds,
    required int addedPlays,
    DateTime? now,
  }) async {
    final raw = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.listeningStatsKey,
    );
    final updated = ListeningStatsTracker.recordIntoBuckets(
      raw,
      addedSeconds: addedSeconds,
      addedPlays: addedPlays,
      now: now,
    );
    await _storage.setValue(HiveBox.listeningStatsKey, updated);
  }

  ListeningStatsSummary getListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    final raw = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.listeningStatsKey,
    );
    final summary = ListeningStatsTracker.summarize(raw, period, now: now);
    if (period == ListeningStatsPeriod.allTime) {
      final lifetimePlays = getTotalPlays();
      if (lifetimePlays > summary.plays) {
        return ListeningStatsSummary(
          period: period,
          listeningDuration: summary.listeningDuration,
          plays: lifetimePlays,
        );
      }
    }
    return summary;
  }

  ListeningStatsSummary getPreviousPeriodListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    final raw = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.listeningStatsKey,
    );
    return ListeningStatsTracker.summarizePreviousPeriod(raw, period, now: now);
  }

  List<DailyListeningEntry> getListeningDailySeries(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    final raw = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.listeningStatsKey,
    );
    return ListeningStatsTracker.dailySeries(raw, period, now: now);
  }

  Future<void> clearListeningStats({
    bool clearLifetimePlayCounts = false,
    bool clearRecentlyPlayed = false,
  }) => _runSerializedMutation(() async {
    await _storage.deleteValue(HiveBox.listeningStatsKey);
    await _storage.deleteValue(HiveBox.dailySongPlaysKey);
    if (clearLifetimePlayCounts) {
      await _storage.setValue(HiveBox.playCountsKey, <String, int>{});
    }
    if (clearRecentlyPlayed) {
      await _storage.setValue(HiveBox.recentlyPlayedSongsKey, <String>[]);
    }
    _statsController.add(null);
  });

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

  Future<void> incrementPlayCount(String songId) =>
      _runSerializedMutation(() async {
        final counts = _getPlayCountsMap();
        counts[songId] = (counts[songId] ?? 0) + 1;
        await _storage.setValue(HiveBox.playCountsKey, counts);
        _statsController.add(null);
      });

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

  Map<String, int> getSongPlayCountsForPeriod(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    final rawDaily = _storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.dailySongPlaysKey,
    );
    return ListeningStatsTracker.summarizeSongPlaysForPeriod(
      rawDaily,
      period,
      lifetimePlayCounts: period == ListeningStatsPeriod.allTime
          ? _getPlayCountsMap()
          : null,
      now: now,
    );
  }

  Future<List<SongModel>> getMostPlayedSongsForPeriod(
    ListeningStatsPeriod period, {
    int limit = 50,
    DateTime? now,
  }) async {
    final counts = getSongPlayCountsForPeriod(period, now: now);
    if (counts.isEmpty) return [];

    final allSongs = await _getAllSongs();
    final songsWithCount = <MapEntry<SongModel, int>>[];

    for (final song in allSongs) {
      final count = counts[song.id.toString()] ?? 0;
      if (count > 0) {
        songsWithCount.add(MapEntry(song, count));
      }
    }

    songsWithCount.sort((a, b) => b.value.compareTo(a.value));
    return songsWithCount.take(limit).map((e) => e.key).toList();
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
        final deleted = await _audioQuery.deleteSong(song.id, path: song.data);
        if (!deleted) {
          return false;
        }
      } on MissingPluginException {
        // Never bypass Android Scoped Storage authorization with raw File.delete().
        return false;
      }
    } else if (song.data.isNotEmpty) {
      final file = File(song.data);
      if (await file.exists()) {
        await file.delete();
      }
    }

    await _runSerializedMutation(() async {
      final favorites = _getFavoriteIds();
      if (favorites.remove(songIdStr)) {
        await _storage.setValue(HiveBox.favoriteSongsKey, favorites);
        _favoritesController.add(favorites.toSet());
      }

      final recents = _getRecentIds();
      if (recents.remove(songIdStr)) {
        await _storage.setValue(HiveBox.recentlyPlayedSongsKey, recents);
      }

      final counts = _getPlayCountsMap();
      if (counts.remove(songIdStr) != null) {
        await _storage.setValue(HiveBox.playCountsKey, counts);
      }

      final rawDailySongPlays = _storage.getNullable<Map<dynamic, dynamic>>(
        HiveBox.dailySongPlaysKey,
      );
      if (rawDailySongPlays != null) {
        final cleanedDaily = ListeningStatsTracker.removeSongFromDailyBuckets(
          rawDailySongPlays,
          songIdStr,
        );
        await _storage.setValue(HiveBox.dailySongPlaysKey, cleanedDaily);
      }

      await _playlistDb.removeSongFromAllPlaylistsUnlocked(song.id);
      _statsController.add(null);
    });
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
    return await _audioQuery.querySongs();
  }

  // ==================== UTILITY ====================

  Future<int> getFavoriteCount() async {
    return _getFavoriteIds().length;
  }

  Future<int> getRecentlyPlayedCount() async {
    return _getRecentIds().length;
  }

  Future<void> clearAll() => _runSerializedMutation(() async {
    await _storage.setValue(HiveBox.favoriteSongsKey, <String>[]);
    await _storage.setValue(HiveBox.recentlyPlayedSongsKey, <String>[]);
    await _storage.setValue(HiveBox.playCountsKey, <String, int>{});
    await _storage.deleteValue(HiveBox.dailySongPlaysKey);
    _favoritesController.add(<String>{});
    _statsController.add(null);
  });
}
