import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/services/audio/playback_accounting.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/listening_history_storage.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_transaction.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class SongRepository {
  SongRepository({
    required this._storage,
    required this._audioQuery,
    required this._playlistDb,
    StorageMutationCoordinator? coordinator,
    Future<Set<String>> Function()? protectedActivityIds,
  }) : _activity = PlaybackActivityTransaction(
         _storage,
         protectedActivityIds: protectedActivityIds,
       ),
       _history = ListeningHistoryStorage(_storage),
       _coordinator =
           coordinator ??
           (sl.isRegistered<StorageMutationCoordinator>()
               ? sl<StorageMutationCoordinator>()
               : StorageMutationCoordinator());

  static const int maxRecentlyPlayed = 50;

  final AppStorage _storage;
  final MediaLibrary _audioQuery;
  final PlaylistDB _playlistDb;
  final StorageMutationCoordinator _coordinator;
  final PlaybackActivityTransaction _activity;
  final ListeningHistoryStorage _history;
  final StreamController<Set<String>> _favoritesController =
      StreamController<Set<String>>.broadcast();
  final StreamController<void> _statsController =
      StreamController<void>.broadcast();

  Future<T> _runSerializedMutation<T>(Future<T> Function() op) =>
      _coordinator.runExclusive(() async {
        if (await _activity.recover()) _statsController.add(null);
        return op();
      });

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

    final allSongs = await getLibrarySongs();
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

    final allSongs = await getLibrarySongs();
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
  }) => _recordActivity(
    addedSeconds: addedSeconds,
    addedPlays: addedPlays,
    now: now,
  );

  /// Records a qualified play and its listening time under a durable receipt.
  Future<void> recordQualifiedPlayAndActivity({
    required String songId,
    int addedSeconds = 0,
    int addedPlays = 0,
    DateTime? now,
    String? activityId,
  }) => _recordActivity(
    songId: songId,
    addedSeconds: addedSeconds,
    addedPlays: addedPlays,
    now: now,
    activityId: activityId ?? newPlaybackActivityId(),
  );

  Future<void> _recordActivity({
    String? songId,
    required int addedSeconds,
    required int addedPlays,
    DateTime? now,
    String? activityId,
  }) => _runSerializedMutation(() async {
    if (addedSeconds <= 0 && addedPlays <= 0) return;
    if (activityId != null && _activity.hasReceipt(activityId)) return;
    final timestamp = now ?? DateTime.now();
    final retentionDay = _history.retentionDay(timestamp);
    final lifetime = _history.lifetime(now: retentionDay);
    final values = <String, Object?>{
      HiveBox.listeningStatsKey: ListeningStatsTracker.recordIntoBuckets(
        _history.daily,
        addedSeconds: addedSeconds,
        addedPlays: addedPlays,
        now: timestamp,
        retentionDay: retentionDay,
      ),
      HiveBox.lifetimeListeningSecondsKey:
          lifetime.seconds +
          addedSeconds.clamp(0, ListeningStatsTracker.maxSecondsPerDay),
      HiveBox.lifetimeListeningPlaysKey:
          lifetime.plays +
          addedPlays.clamp(0, ListeningStatsTracker.maxPlaysPerDay),
    };
    if (songId != null && addedPlays > 0) {
      final counts = _getPlayCountsMap();
      counts[songId] = (counts[songId] ?? 0) + addedPlays;
      values[HiveBox.playCountsKey] = counts;
      values[HiveBox.dailySongPlaysKey] =
          ListeningStatsTracker.recordSongPlaysIntoDailyBuckets(
            _history.dailySongPlays,
            songId: songId,
            addedPlays: addedPlays,
            now: timestamp,
            retentionDay: retentionDay,
          );
    }
    await _activity.commit(values, activityId: activityId);
    _statsController.add(null);
  });

  ListeningStatsSummary getListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) {
    if (period == ListeningStatsPeriod.allTime) {
      final lifetime = _history.lifetime(now: now);
      return ListeningStatsSummary(
        period: period,
        listeningDuration: Duration(seconds: lifetime.seconds),
        plays: lifetime.plays,
      );
    }
    return ListeningStatsTracker.summarize(_history.daily, period, now: now);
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
    final lifetime = _history.lifetime();
    await _activity.commit({
      HiveBox.listeningStatsKey: null,
      HiveBox.dailySongPlaysKey: null,
      HiveBox.lifetimeListeningSecondsKey: clearLifetimePlayCounts
          ? 0
          : lifetime.seconds,
      HiveBox.lifetimeListeningPlaysKey: clearLifetimePlayCounts
          ? 0
          : lifetime.plays,
      if (clearLifetimePlayCounts) HiveBox.playCountsKey: <String, int>{},
      if (clearRecentlyPlayed) HiveBox.recentlyPlayedSongsKey: <String>[],
    });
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
        await _activity.commit({
          HiveBox.playCountsKey: counts,
          HiveBox.lifetimeListeningPlaysKey: _history.lifetime().plays + 1,
        });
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

    final allSongs = await getLibrarySongs();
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

    final allSongs = await getLibrarySongs();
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
        await _activity.commit({
          HiveBox.playCountsKey: counts,
          HiveBox.lifetimeListeningPlaysKey: _history.lifetime().plays,
        });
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

  Future<List<SongModel>> getLibrarySongs() => _audioQuery.querySongs();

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
    await _activity.commit({
      HiveBox.playCountsKey: <String, int>{},
      HiveBox.dailySongPlaysKey: null,
      HiveBox.listeningStatsKey: null,
      HiveBox.lifetimeListeningSecondsKey: 0,
      HiveBox.lifetimeListeningPlaysKey: 0,
    });
    _favoritesController.add(<String>{});
    _statsController.add(null);
  });
}
