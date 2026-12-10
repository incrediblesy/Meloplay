// lib/src/core/services/storage/playlist_db.dart
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playlist_cover_storage.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';

class PlaylistDB {
  Box<dynamic>? _playlistsBox;
  Box<dynamic>? _playlistSongsBox;
  Future<List<SongModel>> Function() _querySongs = () =>
      MediaLibrary().querySongs();
  StorageMutationCoordinator? _coordinator;

  static final PlaylistDB _instance = PlaylistDB._internal();
  factory PlaylistDB() => _instance;
  PlaylistDB._internal();

  @visibleForTesting
  PlaylistDB.forTesting({
    required Box<dynamic> playlistsBox,
    required Box<dynamic> playlistSongsBox,
    Future<List<SongModel>> Function()? querySongs,
    StorageMutationCoordinator? coordinator,
  }) : _playlistsBox = playlistsBox,
       _playlistSongsBox = playlistSongsBox,
       _querySongs = querySongs ?? (() async => const <SongModel>[]),
       _coordinator = coordinator;

  /// Attaches the application-scoped [StorageMutationCoordinator] so all
  /// playlist mutations serialize with [SongRepository] and [BackupService].
  void attachCoordinator(StorageMutationCoordinator coordinator) {
    _coordinator = coordinator;
  }

  StorageMutationCoordinator get _resolvedCoordinator {
    if (_coordinator != null) return _coordinator!;
    if (sl.isRegistered<StorageMutationCoordinator>()) {
      return sl<StorageMutationCoordinator>();
    }
    return _coordinator ??= StorageMutationCoordinator();
  }

  bool get isInitialized => _playlistsBox != null && _playlistSongsBox != null;

  Future<void> init() async {
    if (isInitialized) return;

    await Hive.initFlutter();
    _playlistsBox = await Hive.openBox(HiveBox.playlistsBox);
    _playlistSongsBox = await Hive.openBox(HiveBox.playlistSongsBox);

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

  Future<int> _getNextIdUnlocked() async {
    final counter =
        (_playlistsBoxInstance.get(HiveBox.counterKey) as num?)?.toInt() ?? 0;
    final nextId = counter + 1;
    await _playlistsBoxInstance.put(HiveBox.counterKey, nextId);
    return nextId;
  }

  /// Exports a complete raw snapshot of playlist metadata, stable IDs,
  /// counter, smart rules, descriptions, pin order, artwork paths, and raw
  /// track membership IDs (including currently-unavailable/offline tracks).
  ///
  /// Must be called inside a [StorageMutationCoordinator] exclusive transaction.
  Future<Map<String, dynamic>> exportRawSnapshotUnlocked() async {
    if (!isInitialized) {
      // Fallback for in-memory test subclasses that override CRUD without Hive.
      final playlists = await getPlaylists();
      var maxId = 0;
      final records = <Map<String, dynamic>>[];
      for (final p in playlists) {
        if (p.id > maxId) maxId = p.id;
        records.add({
          'id': p.id,
          'data': <String, dynamic>{
            'name': p.playlist,
            'songCount': p.numOfSongs,
            'description': p.description,
            'coverPath': ?p.coverPath,
            'isPinned': p.isPinned,
            'pinOrder': p.pinOrder,
            'isSmart': p.isSmart,
            if (p.smartDefinition != null)
              'smartDefinition': p.smartDefinition!.toJson(),
          },
          'songIds': getStoredSongIds(p.id),
        });
      }
      return <String, dynamic>{'counter': maxId, 'records': records};
    }

    final counter =
        (_playlistsBoxInstance.get(HiveBox.counterKey) as num?)?.toInt() ?? 0;
    final records = <Map<String, dynamic>>[];
    for (final key in _playlistsBoxInstance.keys) {
      if (key is! int) continue;
      final raw = _playlistsBoxInstance.get(key);
      if (raw is! Map) continue;
      records.add({
        'id': key,
        'data': _deepCopyMap(raw),
        'songIds': _readSongIds(key),
      });
    }
    records.sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    return <String, dynamic>{'counter': counter, 'records': records};
  }

  /// Atomically restores a raw snapshot produced by [exportRawSnapshotUnlocked]
  /// without deleting any cover artwork files on disk.
  ///
  /// Must be called inside a [StorageMutationCoordinator] exclusive transaction.
  Future<void> restoreRawSnapshotUnlocked(Map<String, dynamic> snapshot) async {
    if (!isInitialized) {
      final current = await getPlaylists();
      for (final p in current) {
        await deletePlaylistUnlocked(p.id, deleteCover: false);
      }
      final records = snapshot['records'];
      if (records is List) {
        for (final rec in records.whereType<Map<dynamic, dynamic>>()) {
          final data = rec['data'];
          if (data is! Map) continue;
          final name = (data['name'] as String?) ?? '';
          if (name.isEmpty) continue;
          final isSmart = data['isSmart'] == true;
          final rawSmart = data['smartDefinition'];
          final id = isSmart && rawSmart is Map
              ? await createSmartPlaylistUnlocked(
                  name,
                  SmartPlaylistDefinition.fromJson(rawSmart),
                  description: (data['description'] as String?) ?? '',
                  isPinned: data['isPinned'] == true,
                  pinOrder: (data['pinOrder'] as num?)?.toInt() ?? 0,
                )
              : await createPlaylistWithMetadataUnlocked(
                  name,
                  description: (data['description'] as String?) ?? '',
                  coverPath: data['coverPath'] as String?,
                  isPinned: data['isPinned'] == true,
                  pinOrder: (data['pinOrder'] as num?)?.toInt() ?? 0,
                );
          final songIds = rec['songIds'];
          if (!isSmart && songIds is List) {
            for (final sid in songIds) {
              if (sid is num) {
                await addToPlaylistUnlocked(
                  id,
                  SongModel({'_id': sid.toInt(), 'title': ''}),
                );
              }
            }
          }
        }
      }
      return;
    }

    // Clear all existing playlist records and song lists without touching files.
    final intKeys = _playlistsBoxInstance.keys.whereType<int>().toList();
    for (final key in intKeys) {
      await _playlistsBoxInstance.delete(key);
    }
    await _playlistSongsBoxInstance.clear();

    var maxId = 0;
    final records = snapshot['records'];
    if (records is List) {
      for (final rec in records.whereType<Map<dynamic, dynamic>>()) {
        final id = (rec['id'] as num?)?.toInt();
        final rawData = rec['data'];
        if (id == null || id <= 0 || rawData is! Map) continue;
        if (id > maxId) maxId = id;
        final data = _deepCopyMap(rawData);
        final rawSongIds = rec['songIds'];
        final songIds = rawSongIds is List
            ? rawSongIds.whereType<num>().map((e) => e.toInt()).toList()
            : <int>[];
        await _playlistsBoxInstance.put(id, data);
        if (songIds.isNotEmpty) {
          await _playlistSongsBoxInstance.put(id.toString(), songIds);
        }
      }
    }

    final snapshotCounter = (snapshot['counter'] as num?)?.toInt() ?? maxId;
    final restoredCounter = snapshotCounter > maxId ? snapshotCounter : maxId;
    await _playlistsBoxInstance.put(HiveBox.counterKey, restoredCounter);
  }

  static Map<String, dynamic> _deepCopyMap(Map<dynamic, dynamic> source) {
    final result = <String, dynamic>{};
    source.forEach((k, v) {
      result[k.toString()] = _deepCopyValue(v);
    });
    return result;
  }

  static dynamic _deepCopyValue(dynamic value) {
    if (value is Map) return _deepCopyMap(value);
    if (value is List) return value.map(_deepCopyValue).toList();
    return value;
  }

  // Playlist CRUD
  Future<List<Playlist>> getPlaylists() async {
    try {
      final playlists = <Playlist>[];
      for (final key in _playlistsBoxInstance.keys) {
        if (key is! int) continue;
        final data = _playlistsBoxInstance.get(key);
        if (data is Map) {
          final isSmart = data['isSmart'] == true;
          final rawSmart = data['smartDefinition'];
          final smartDef = (isSmart && rawSmart is Map)
              ? SmartPlaylistDefinition.fromJson(rawSmart)
              : null;
          playlists.add(
            Playlist(
              id: key,
              playlist: (data['name'] as String?) ?? 'Playlist',
              numOfSongs: (data['songCount'] as int?) ?? 0,
              description: (data['description'] as String?) ?? '',
              coverPath: data['coverPath'] as String?,
              isPinned: data['isPinned'] == true,
              pinOrder: (data['pinOrder'] as num?)?.toInt() ?? 0,
              isSmart: isSmart,
              smartDefinition: smartDef,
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

  Future<List<Playlist>> getPinnedPlaylists() async {
    final all = await getPlaylists();
    final pinned = all.where((p) => p.isPinned).toList()
      ..sort((a, b) {
        final cmp = a.pinOrder.compareTo(b.pinOrder);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    return pinned;
  }

  Future<int> createPlaylist(String name) => createPlaylistWithMetadata(name);

  Future<int> createPlaylistWithMetadata(
    String name, {
    String description = '',
    String? coverPath,
    bool isPinned = false,
    int pinOrder = 0,
  }) => _resolvedCoordinator.runExclusive(
    () => createPlaylistWithMetadataUnlocked(
      name,
      description: description,
      coverPath: coverPath,
      isPinned: isPinned,
      pinOrder: pinOrder,
    ),
  );

  Future<int> createPlaylistWithMetadataUnlocked(
    String name, {
    String description = '',
    String? coverPath,
    bool isPinned = false,
    int pinOrder = 0,
  }) async {
    final id = await _getNextIdUnlocked();
    await _playlistsBoxInstance.put(id, {
      'name': name,
      'songCount': 0,
      'description': description,
      'coverPath': ?coverPath,
      'isPinned': isPinned,
      'pinOrder': pinOrder,
      'isSmart': false,
      'createdAt': DateTime.now().toIso8601String(),
    });
    return id;
  }

  Future<int> createSmartPlaylist(
    String name,
    SmartPlaylistDefinition definition, {
    String description = '',
    bool isPinned = false,
    int pinOrder = 0,
  }) => _resolvedCoordinator.runExclusive(
    () => createSmartPlaylistUnlocked(
      name,
      definition,
      description: description,
      isPinned: isPinned,
      pinOrder: pinOrder,
    ),
  );

  Future<int> createSmartPlaylistUnlocked(
    String name,
    SmartPlaylistDefinition definition, {
    String description = '',
    bool isPinned = false,
    int pinOrder = 0,
  }) async {
    if (!definition.isValidDefinition) {
      throw ArgumentError('Invalid smart playlist definition');
    }
    final id = await _getNextIdUnlocked();
    await _playlistsBoxInstance.put(id, {
      'name': name,
      'songCount': 0,
      'description': description,
      'isPinned': isPinned,
      'pinOrder': pinOrder,
      'isSmart': true,
      'smartDefinition': definition.toJson(),
      'createdAt': DateTime.now().toIso8601String(),
    });
    return id;
  }

  Future<void> renamePlaylist(int id, String newName) async {
    await updatePlaylistMetadata(id, name: newName);
  }

  Future<void> updatePlaylistMetadata(
    int id, {
    String? name,
    String? description,
    String? coverPath,
    bool clearCover = false,
    SmartPlaylistDefinition? smartDefinition,
  }) => _resolvedCoordinator.runExclusive(() async {
    final raw = _playlistsBoxInstance.get(id);
    if (raw is Map) {
      final data = Map<String, dynamic>.from(raw);
      final oldCover = data['coverPath'] as String?;
      if (name != null) data['name'] = name;
      if (description != null) data['description'] = description;
      if (clearCover) {
        data.remove('coverPath');
      } else if (coverPath != null) {
        data['coverPath'] = coverPath;
      }
      if (smartDefinition != null) {
        if (!smartDefinition.isValidDefinition) {
          throw ArgumentError('Invalid smart playlist definition');
        }
        data['isSmart'] = true;
        data['smartDefinition'] = smartDefinition.toJson();
      }
      await _playlistsBoxInstance.put(id, data);
      if (oldCover != null &&
          (clearCover || (coverPath != null && coverPath != oldCover))) {
        final all = await getPlaylists();
        await PlaylistCoverStorage.deleteIfUnreferenced(
          oldCover,
          activeCoverPaths: all.map((p) => p.coverPath),
        );
      }
    }
  });

  Future<void> setPlaylistPinned(int id, bool pinned, {int? pinOrder}) =>
      _resolvedCoordinator.runExclusive(() async {
        final raw = _playlistsBoxInstance.get(id);
        if (raw is Map) {
          final data = Map<String, dynamic>.from(raw);
          data['isPinned'] = pinned;
          if (pinned) {
            if (pinOrder != null) {
              data['pinOrder'] = pinOrder;
            } else if (data['pinOrder'] == null) {
              final pinnedList = await getPinnedPlaylists();
              data['pinOrder'] = pinnedList.length;
            }
          }
          await _playlistsBoxInstance.put(id, data);
        }
      });

  Future<void> reorderPinnedPlaylists(List<int> orderedIds) =>
      _resolvedCoordinator.runExclusive(() async {
        for (var i = 0; i < orderedIds.length; i++) {
          final raw = _playlistsBoxInstance.get(orderedIds[i]);
          if (raw is Map) {
            final data = Map<String, dynamic>.from(raw);
            data['isPinned'] = true;
            data['pinOrder'] = i;
            await _playlistsBoxInstance.put(orderedIds[i], data);
          }
        }
      });

  Future<void> deletePlaylist(int id) => _resolvedCoordinator.runExclusive(
    () => deletePlaylistUnlocked(id, deleteCover: true),
  );

  Future<void> deletePlaylistUnlocked(int id, {bool deleteCover = true}) async {
    final raw = _playlistsBoxInstance.get(id);
    final oldCover = raw is Map ? raw['coverPath'] as String? : null;
    await _playlistsBoxInstance.delete(id);
    await _playlistSongsBoxInstance.delete(id.toString());
    if (deleteCover && oldCover != null) {
      final remaining = await getPlaylists();
      await PlaylistCoverStorage.deleteIfUnreferenced(
        oldCover,
        activeCoverPaths: remaining.map((p) => p.coverPath),
      );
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

  Future<void> addToPlaylist(int playlistId, SongModel song) =>
      _resolvedCoordinator.runExclusive(
        () => addToPlaylistUnlocked(playlistId, song),
      );

  Future<void> addToPlaylistUnlocked(int playlistId, SongModel song) async {
    final key = playlistId.toString();
    final songIds = _readSongIds(playlistId);

    if (!songIds.contains(song.id)) {
      songIds.add(song.id);
      await _playlistSongsBoxInstance.put(key, songIds);
      await _updatePlaylistSongCountUnlocked(playlistId);
    }
  }

  Future<void> addMultipleToPlaylist(int playlistId, List<SongModel> songs) =>
      _resolvedCoordinator.runExclusive(() async {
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
          await _updatePlaylistSongCountUnlocked(playlistId);
        }
      });

  Future<void> removeFromPlaylist(int playlistId, int songId) =>
      _resolvedCoordinator.runExclusive(
        () => _removeFromPlaylistUnlocked(playlistId, songId),
      );

  Future<void> _removeFromPlaylistUnlocked(int playlistId, int songId) async {
    final key = playlistId.toString();
    final songIds = _readSongIds(playlistId);

    if (songIds.remove(songId)) {
      await _playlistSongsBoxInstance.put(key, songIds);
      await _updatePlaylistSongCountUnlocked(playlistId);
    }
  }

  Future<void> removeMultipleFromPlaylist(int playlistId, List<int> songIds) =>
      _resolvedCoordinator.runExclusive(() async {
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
          await _updatePlaylistSongCountUnlocked(playlistId);
        }
      });

  Future<void> clearPlaylist(int playlistId) =>
      _resolvedCoordinator.runExclusive(() async {
        final key = playlistId.toString();
        await _playlistSongsBoxInstance.put(key, <int>[]);
        await _updatePlaylistSongCountUnlocked(playlistId);
      });

  Future<void> _updatePlaylistSongCountUnlocked(int playlistId) async {
    final key = playlistId.toString();
    final songIds = _playlistSongsBoxInstance.get(key, defaultValue: <int>[]);
    final data = _playlistsBoxInstance.get(playlistId);

    if (data is Map) {
      final copy = Map<String, dynamic>.from(data);
      copy['songCount'] = (songIds as List).length;
      await _playlistsBoxInstance.put(playlistId, copy);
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
  Future<void> removeSongFromAllPlaylists(int songId) => _resolvedCoordinator
      .runExclusive(() => removeSongFromAllPlaylistsUnlocked(songId));

  /// Removes [songId] from all playlists without acquiring the coordinator.
  /// Must be called from inside an active [StorageMutationCoordinator]
  /// transaction (e.g. [SongRepository.deleteSong]).
  Future<void> removeSongFromAllPlaylistsUnlocked(int songId) async {
    final playlists = await getPlaylists();
    for (final playlist in playlists) {
      await _removeFromPlaylistUnlocked(playlist.id, songId);
    }
  }

  // Utility method to reset all data (for debugging)
  Future<void> resetAllData() => _resolvedCoordinator.runExclusive(() async {
    await _playlistsBoxInstance.clear();
    await _playlistSongsBoxInstance.clear();
    await _playlistsBoxInstance.put(HiveBox.counterKey, 0);
  });
}
