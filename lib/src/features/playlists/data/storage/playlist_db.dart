import 'package:meloplay/src/features/playlists/data/storage/playlist_queries.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_snapshot_store.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_cover_storage.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/features/playlists/data/pinned_playlist_reader.dart';

class PlaylistDB implements PinnedPlaylistReader {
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
       _coordinator = coordinator ?? StorageMutationCoordinator();

  /// Attaches the application-scoped [StorageMutationCoordinator] so all
  /// playlist mutations serialize with [SongRepository] and [BackupService].
  void attachCoordinator(StorageMutationCoordinator coordinator) {
    _coordinator = coordinator;
  }

  StorageMutationCoordinator get _resolvedCoordinator {
    if (_coordinator != null) return _coordinator!;
    throw StateError(
      'PlaylistDB must be attached to the application storage coordinator.',
    );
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

  static const int maxPlaylistNameLength = 4096;
  static const int maxPlaylistDescriptionLength = 65536;

  static void _validateMetadata(String name, String description) {
    if (name.length > maxPlaylistNameLength ||
        description.length > maxPlaylistDescriptionLength) {
      throw ArgumentError('Playlist metadata exceeds backup limits');
    }
  }

  Future<int> _getNextIdUnlocked() async {
    final counter =
        (_playlistsBoxInstance.get(HiveBox.counterKey) as num?)?.toInt() ?? 0;
    final nextId = counter + 1;
    await _playlistsBoxInstance.put(HiveBox.counterKey, nextId);
    return nextId;
  }

  PlaylistSnapshotStore get _snapshots => PlaylistSnapshotStore(
    _playlistsBoxInstance,
    _playlistSongsBoxInstance,
    _readSongIds,
  );

  Future<Map<String, dynamic>> exportRawSnapshotUnlocked() async =>
      _snapshots.exportRawSnapshotUnlocked();

  Future<void> flushRestoreWrites() async => _snapshots.flushRestoreWrites();

  Future<void> restoreRawSnapshotUnlocked(
    Map<String, dynamic> snapshot,
  ) async => _snapshots.restoreRawSnapshotUnlocked(snapshot);

  late final _queries = PlaylistQueries(
    () => _playlistsBoxInstance,
    _readSongIds,
    _querySongs,
  );

  Future<List<Playlist>> getPlaylists() => _queries.getPlaylists();

  @override
  Future<List<Playlist>> getPinnedPlaylists() => _queries.getPinnedPlaylists();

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
    _validateMetadata(name, description);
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
    String? coverPath,
  }) async {
    if (!definition.isValidDefinition) {
      throw ArgumentError('Invalid smart playlist definition');
    }
    _validateMetadata(name, description);
    final id = await _getNextIdUnlocked();
    await _playlistsBoxInstance.put(id, {
      'name': name,
      'songCount': 0,
      'description': description,
      'coverPath': ?coverPath,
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
    _validateMetadata(name ?? '', description ?? '');
    final raw = _playlistsBoxInstance.get(id);
    if (raw is! Map) {
      throw StateError('Playlist not found');
    }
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

  Future<({List<SongModel> songs, int missingCount, List<int> allIds})>
  getPlaylistAvailability(int playlistId, {bool rethrowErrors = false}) =>
      _queries.getPlaylistAvailability(
        playlistId,
        rethrowErrors: rethrowErrors,
      );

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

  Future<void> addToPlaylistUnlocked(int playlistId, SongModel song) =>
      addSongIdsUnlocked(playlistId, [song.id]);

  Future<void> addMultipleToPlaylist(int playlistId, List<SongModel> songs) =>
      _resolvedCoordinator.runExclusive(
        () => addSongIdsUnlocked(playlistId, songs.map((song) => song.id)),
      );

  Future<void> addSongIdsUnlocked(
    int playlistId,
    Iterable<int> incoming,
  ) async {
    final songIds = _readSongIds(playlistId);
    final seen = songIds.toSet();
    final additions = incoming.where(seen.add).toList();
    if (additions.isEmpty) return;
    await _playlistSongsBoxInstance.put(playlistId.toString(), [
      ...songIds,
      ...additions,
    ]);
    await _updatePlaylistSongCountUnlocked(playlistId);
  }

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
