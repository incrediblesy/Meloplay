import 'dart:async';

import 'package:meloplay/src/features/library/data/repositories/favorite_tracks.dart';
import 'package:meloplay/src/features/library/data/repositories/song_file_deletion.dart';
import 'package:meloplay/src/features/listening_history/data/recent_tracks.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/features/listening_history/data/listening_history_queries.dart';
import 'package:meloplay/src/features/playback/engine/playback_accounting.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/listening_history/data/listening_history_storage.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_transaction.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/library/data/song_catalog.dart';

class SongRepository implements SongCatalog {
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
       _favorites = FavoriteTracks(_storage, _audioQuery),
       _recents = RecentTracks(_storage, _audioQuery),
       _listeningQueries = ListeningHistoryQueries(
         storage: _storage,
         mediaLibrary: _audioQuery,
         historyStorage: ListeningHistoryStorage(_storage),
       ),
       _coordinator = coordinator ?? StorageMutationCoordinator();

  static const int maxRecentlyPlayed = RecentTracks.maxEntries;

  final AppStorage _storage;
  final FavoriteTracks _favorites;
  final RecentTracks _recents;
  final MediaLibrary _audioQuery;
  final PlaylistDB _playlistDb;
  final StorageMutationCoordinator _coordinator;
  final PlaybackActivityTransaction _activity;
  final ListeningHistoryStorage _history;
  final ListeningHistoryQueries _listeningQueries;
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
  @override
  Stream<void> get statsStream => _statsController.stream;

  Future<void> dispose() async {
    await _favoritesController.close();
    await _statsController.close();
  }

  /// Broadcasts a coherent refresh after an external transaction (e.g. backup
  /// restore or startup recovery) commits or rolls back.
  void notifyExternalDataChanged() {
    if (!_favoritesController.isClosed) {
      _favoritesController.add(_favorites.readIds().toSet());
    }
    if (!_statsController.isClosed) {
      _statsController.add(null);
    }
  }

  // ==================== FAVORITES ====================

  Future<void> toggleFavorite(String songId) =>
      _runSerializedMutation(() async {
        final favorites = _favorites.readIds();

        if (favorites.contains(songId)) {
          favorites.remove(songId);
        } else {
          favorites.add(songId);
        }

        await _favorites.save(favorites);
        _favoritesController.add(favorites.toSet());
      });

  Future<void> addToFavorites(String songId) =>
      _runSerializedMutation(() async {
        final favorites = _favorites.readIds();
        if (!favorites.contains(songId)) {
          favorites.add(songId);
          await _favorites.save(favorites);
          _favoritesController.add(favorites.toSet());
        }
      });

  Future<void> removeFromFavorites(String songId) =>
      _runSerializedMutation(() async {
        final favorites = _favorites.readIds();
        if (favorites.remove(songId)) {
          await _favorites.save(favorites);
          _favoritesController.add(favorites.toSet());
        }
      });

  @override
  bool isFavorite(String songId) {
    return _favorites.readIds().contains(songId);
  }

  @override
  Set<String> favoriteIdsSnapshot() => _favorites.readIds().toSet();

  @override
  Map<String, int> playCountsSnapshot() => _getPlayCountsMap();

  Future<List<SongModel>> getFavoriteSongs() => _favorites.readSongs();

  // ==================== RECENTLY PLAYED ====================

  Future<void> addToRecentlyPlayed(String songId) =>
      _runSerializedMutation(() => _recents.record(songId));

  Future<List<SongModel>> getRecentlyPlayedSongs() => _recents.readSongs();

  @override
  Future<SongModel?> getLastPlayedSong() async {
    final recents = await getRecentlyPlayedSongs();
    return recents.isNotEmpty ? recents.first : null;
  }

  @override
  Future<List<RecentAlbumEntry>> getRecentlyPlayedAlbums({
    int limit = 20,
  }) async {
    final recentSongs = await getRecentlyPlayedSongs();
    if (recentSongs.isEmpty) return const [];
    final librarySongs = await getLibrarySongs();
    return ListeningStatsTracker.deriveRecentAlbums(
      recentSongs,
      librarySongs: librarySongs,
      limit: limit,
    );
  }

  Future<void> clearRecentlyPlayed() => _runSerializedMutation(() async {
    await _recents.save(<String>[]);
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

  @override
  ListeningStatsSummary getListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) => _listeningQueries.getListeningStats(period, now: now);

  @override
  ListeningStatsSummary getPreviousPeriodListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) => _listeningQueries.getPreviousPeriodListeningStats(period, now: now);

  @override
  List<DailyListeningEntry> getListeningDailySeries(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) => _listeningQueries.getListeningDailySeries(period, now: now);

  @override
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
    return _listeningQueries.getPlayCounts();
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

  @override
  int getPlayCount(String songId) => _listeningQueries.getPlayCount(songId);

  int getTotalPlays() => _listeningQueries.getTotalPlays();

  int getTotalPlaysForSongs(List<SongModel> songs) =>
      _listeningQueries.getTotalPlaysForSongs(songs);

  @override
  Map<String, int> getSongPlayCountsForPeriod(
    ListeningStatsPeriod period, {
    DateTime? now,
  }) => _listeningQueries.getSongPlayCountsForPeriod(period, now: now);

  Future<List<SongModel>> getMostPlayedSongsForPeriod(
    ListeningStatsPeriod period, {
    int limit = 50,
    DateTime? now,
  }) => _listeningQueries.getMostPlayedSongsForPeriod(
    period,
    limit: limit,
    now: now,
  );

  Future<List<SongModel>> getMostPlayedSongs({int limit = 50}) =>
      _listeningQueries.getMostPlayedSongs(limit: limit);

  // ==================== DELETE SONG ====================

  /// Deletes the audio file from device storage (using MediaStore on Android
  /// 10+/11+ Scoped Storage) and cleans up references in favorites, recently
  /// played, play counts, and custom playlists.
  @override
  Future<bool> deleteSong(SongModel song) async {
    final songIdStr = song.id.toString();

    if (!await deleteSongFile(_audioQuery, song)) return false;

    await _runSerializedMutation(() async {
      final values = <String, Object?>{};
      final favorites = _favorites.readIds();
      final favoritesChanged = favorites.remove(songIdStr);
      if (favoritesChanged) {
        values[HiveBox.favoriteSongsKey] = favorites;
      }

      final recents = _recents.readIds();
      if (recents.remove(songIdStr)) {
        values[HiveBox.recentlyPlayedSongsKey] = recents;
      }

      final counts = _getPlayCountsMap();
      if (counts.remove(songIdStr) != null) {
        values[HiveBox.playCountsKey] = counts;
        values[HiveBox.lifetimeListeningPlaysKey] = _history.lifetime().plays;
      }

      final rawDailySongPlays = _storage.getNullable<Map<dynamic, dynamic>>(
        HiveBox.dailySongPlaysKey,
      );
      if (rawDailySongPlays != null) {
        values[HiveBox.dailySongPlaysKey] =
            ListeningStatsTracker.removeSongFromDailyBuckets(
              rawDailySongPlays,
              songIdStr,
            );
      }

      if (values.isNotEmpty) {
        await _activity.commit(values);
      }
      if (favoritesChanged) {
        _favoritesController.add(favorites.toSet());
      }

      await _playlistDb.removeSongFromAllPlaylistsUnlocked(song.id);
      _statsController.add(null);
    });
    return true;
  }

  // ==================== PRIVATE HELPERS ====================

  @override
  Future<List<SongModel>> getLibrarySongs() => _audioQuery.querySongs();

  // ==================== UTILITY ====================

  Future<int> getFavoriteCount() async {
    return _favorites.readIds().length;
  }

  Future<int> getRecentlyPlayedCount() async {
    return _recents.readIds().length;
  }

  Future<void> clearAll() => _runSerializedMutation(() async {
    await _activity.commit({
      HiveBox.favoriteSongsKey: <String>[],
      HiveBox.recentlyPlayedSongsKey: <String>[],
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
