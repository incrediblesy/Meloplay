import 'dart:convert';
import 'dart:io';

import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/media/media_library.dart';

/// Pure-Dart representation of an exported Meloplay backup.
class BackupPayload {
  const BackupPayload({
    required this.version,
    required this.exportedAt,
    required this.favoriteIds,
    required this.playCounts,
    required this.settings,
    required this.playlists,
    this.trackMetadata = const {},
  });

  final int version;
  final String exportedAt;
  final List<String> favoriteIds;
  final Map<String, int> playCounts;
  final Map<String, dynamic> settings;
  final List<BackupPlaylist> playlists;
  final Map<String, Map<String, dynamic>> trackMetadata;

  Map<String, dynamic> toJson() => {
    'version': version,
    'exportedAt': exportedAt,
    'favoriteIds': favoriteIds,
    'playCounts': playCounts,
    'settings': settings,
    'playlists': playlists.map((p) => p.toJson()).toList(),
    if (trackMetadata.isNotEmpty) 'trackMetadata': trackMetadata,
  };

  factory BackupPayload.fromJson(Map<String, dynamic> json) {
    final rawVersion = json['version'];
    if (rawVersion != null && rawVersion is! num) {
      throw const FormatException('Invalid backup version');
    }
    final version = (rawVersion as num?)?.toInt() ?? 1;
    if (version < 1 || version > BackupService.currentVersion) {
      throw FormatException('Unsupported backup version: $version');
    }

    final rawFavorites = json['favoriteIds'] as List<dynamic>? ?? const [];
    final rawCounts = json['playCounts'] as Map<String, dynamic>? ?? const {};
    final rawSettings = json['settings'] as Map<String, dynamic>? ?? const {};
    final rawPlaylists = json['playlists'] as List<dynamic>? ?? const [];
    final rawMetadata =
        json['trackMetadata'] as Map<String, dynamic>? ?? const {};

    final trackMetadata = <String, Map<String, dynamic>>{};
    for (final entry in rawMetadata.entries) {
      if (entry.value is Map<dynamic, dynamic>) {
        trackMetadata[entry.key] = Map<String, dynamic>.from(
          entry.value as Map<dynamic, dynamic>,
        );
      }
    }

    return BackupPayload(
      version: version,
      exportedAt: json['exportedAt'] as String? ?? '',
      favoriteIds: rawFavorites.map((e) => e.toString()).toList(),
      playCounts: rawCounts.map(
        (key, value) => MapEntry(key, (value as num?)?.toInt() ?? 0),
      ),
      settings: Map<String, dynamic>.from(rawSettings),
      playlists: rawPlaylists
          .whereType<Map<String, dynamic>>()
          .map(BackupPlaylist.fromJson)
          .toList(),
      trackMetadata: trackMetadata,
    );
  }
}

class BackupPlaylist {
  const BackupPlaylist({required this.name, required this.songs});

  final String name;
  final List<Map<String, dynamic>> songs;

  Map<String, dynamic> toJson() => {'name': name, 'songs': songs};

  factory BackupPlaylist.fromJson(Map<String, dynamic> json) {
    final rawSongs = json['songs'] as List<dynamic>? ?? const [];
    return BackupPlaylist(
      name: (json['name'] as String? ?? '').trim(),
      songs: rawSongs
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
    );
  }
}

class BackupRestoreSummary {
  const BackupRestoreSummary({
    required this.favoritesCount,
    required this.playlistsCount,
    required this.playCountsCount,
  });

  final int favoritesCount;
  final int playlistsCount;
  final int playCountsCount;
}

class BackupService {
  BackupService({
    AppStorage? storage,
    PlaylistDB? playlistDb,
    Future<List<SongModel>> Function()? loadLibrarySongs,
  }) : _storage = storage ?? sl<AppStorage>(),
       _playlistDb = playlistDb ?? PlaylistDB(),
       _loadLibrarySongs = loadLibrarySongs ?? _defaultLoadLibrarySongs;

  final AppStorage _storage;
  final PlaylistDB _playlistDb;
  final Future<List<SongModel>> Function() _loadLibrarySongs;

  static Future<List<SongModel>> _defaultLoadLibrarySongs() =>
      MediaLibrary().querySongs();

  Future<List<SongModel>> _safeLoadLibrarySongs() async {
    try {
      return await _loadLibrarySongs();
    } catch (_) {
      return const <SongModel>[];
    }
  }

  static String _baseNameLower(String path) =>
      path.split(RegExp(r'[/\\]')).last.toLowerCase();

  static const int currentVersion = 1;

  static const Set<String> allowedSettingsKeys = {
    HiveBox.themeKey,
    HiveBox.themeModeKey,
    HiveBox.amoledBlackKey,
    HiveBox.dynamicColorKey,
    HiveBox.artworkColorKey,
    HiveBox.localeKey,
    HiveBox.minSongDurationKey,
    HiveBox.minSongSizeKey,
    HiveBox.excludedFoldersKey,
    HiveBox.skipSilenceKey,
    HiveBox.equalizerEnabledKey,
    HiveBox.equalizerBandsKey,
    HiveBox.equalizerPresetKey,
    HiveBox.equalizerCustomPresetsKey,
    HiveBox.albumsSortKey,
    HiveBox.albumsGridViewKey,
    HiveBox.artistsSortKey,
    HiveBox.artistsGridViewKey,
    HiveBox.genresSortKey,
    HiveBox.foldersSortKey,
  };

  static String encodeBackup(BackupPayload payload) =>
      const JsonEncoder.withIndent('  ').convert(payload.toJson());

  static BackupPayload decodeBackup(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup JSON format');
    }
    return BackupPayload.fromJson(decoded);
  }

  Future<String> exportToJson() async {
    await _playlistDb.init();

    final favoriteIds = List<String>.from(
      _storage.getValue<List<dynamic>>(
        HiveBox.favoriteSongsKey,
        defaultValue: const <String>[],
      ),
    );

    final rawCounts = Map<dynamic, dynamic>.from(
      _storage.getValue<Map<dynamic, dynamic>>(
        HiveBox.playCountsKey,
        defaultValue: const <String, int>{},
      ),
    );
    final playCounts = rawCounts.map(
      (key, value) => MapEntry(key.toString(), (value as num?)?.toInt() ?? 0),
    );

    final settings = <String, dynamic>{
      for (final key in allowedSettingsKeys)
        key: _storage.getNullable<dynamic>(key),
    }..removeWhere((_, value) => value == null);

    final playlists = await _playlistDb.getPlaylists();
    final backupPlaylists = <BackupPlaylist>[];
    for (final playlist in playlists) {
      final songs = await _playlistDb.getPlaylistSongs(
        playlist.id,
        rethrowErrors: true,
      );
      backupPlaylists.add(
        BackupPlaylist(
          name: playlist.playlist,
          songs: songs.map((s) => Map<String, dynamic>.from(s.getMap)).toList(),
        ),
      );
    }

    final trackMetadata = <String, Map<String, dynamic>>{};
    final trackedIds = <String>{...favoriteIds, ...playCounts.keys};
    if (trackedIds.isNotEmpty) {
      final librarySongs = await _safeLoadLibrarySongs();
      for (final song in librarySongs) {
        final key = song.id.toString();
        if (trackedIds.contains(key)) {
          trackMetadata[key] = {
            'title': song.title,
            'artist': song.artist ?? '',
            'fileName': _baseNameLower(song.data),
          };
        }
      }
    }

    final payload = BackupPayload(
      version: currentVersion,
      exportedAt: DateTime.now().toIso8601String(),
      favoriteIds: favoriteIds,
      playCounts: playCounts,
      settings: settings,
      playlists: backupPlaylists,
      trackMetadata: trackMetadata,
    );

    return encodeBackup(payload);
  }

  Future<File> writeBackupTempFile() async {
    final json = await exportToJson();
    final file = File('${Directory.systemTemp.path}/meloplay_backup.json');
    await file.writeAsString(json);
    return file;
  }

  Future<BackupRestoreSummary> restoreFromJson(String rawJson) async {
    final payload = decodeBackup(rawJson);
    await _playlistDb.init();

    final previousStorage = <String, dynamic>{};
    void snapshotKey(String key) {
      if (!previousStorage.containsKey(key)) {
        previousStorage[key] = _storage.getNullable<dynamic>(key);
      }
    }

    final librarySongs = await _safeLoadLibrarySongs();
    final remapper = _CrossDeviceSongMatcher(
      librarySongs: librarySongs,
      metadata: payload.trackMetadata,
    );

    final resolvedFavorites = remapper.remapFavoriteIds(payload.favoriteIds);
    final resolvedPlayCounts = remapper.remapPlayCounts(payload.playCounts);

    final createdPlaylistIds = <int>[];
    int restoredPlaylists = 0;

    try {
      if (resolvedFavorites.isNotEmpty) {
        snapshotKey(HiveBox.favoriteSongsKey);
        await _storage.setValue(HiveBox.favoriteSongsKey, resolvedFavorites);
      }

      if (resolvedPlayCounts.isNotEmpty) {
        snapshotKey(HiveBox.playCountsKey);
        await _storage.setValue(HiveBox.playCountsKey, resolvedPlayCounts);
      }

      for (final entry in payload.settings.entries) {
        if (allowedSettingsKeys.contains(entry.key)) {
          snapshotKey(entry.key);
          await _storage.setValue(entry.key, entry.value);
        }
      }

      final existing = await _playlistDb.getPlaylists();
      final existingNames = existing
          .map((p) => p.playlist.toLowerCase())
          .toSet();

      for (final playlist in payload.playlists) {
        if (playlist.name.isEmpty ||
            existingNames.contains(playlist.name.toLowerCase())) {
          continue;
        }
        final id = await _playlistDb.createPlaylist(playlist.name);
        if (id > 0) {
          createdPlaylistIds.add(id);
          existingNames.add(playlist.name.toLowerCase());
          for (final songMap in playlist.songs) {
            await _playlistDb.addToPlaylist(
              id,
              remapper.resolvePlaylistSong(songMap),
            );
          }
          restoredPlaylists++;
        }
      }
    } catch (_) {
      for (final entry in previousStorage.entries) {
        if (entry.value == null) {
          await _storage.deleteValue(entry.key);
        } else {
          await _storage.setValue(entry.key, entry.value);
        }
      }
      for (final id in createdPlaylistIds) {
        await _playlistDb.deletePlaylist(id);
      }
      rethrow;
    }

    return BackupRestoreSummary(
      favoritesCount: resolvedFavorites.length,
      playlistsCount: restoredPlaylists,
      playCountsCount: resolvedPlayCounts.length,
    );
  }
}

class _CrossDeviceSongMatcher {
  _CrossDeviceSongMatcher({
    required List<SongModel> librarySongs,
    required this.metadata,
  }) : _byId = {for (final s in librarySongs) s.id.toString(): s},
       _byFileName = _groupByFileName(librarySongs),
       _byTitleArtist = _groupByTitleArtist(librarySongs);

  final Map<String, Map<String, dynamic>> metadata;
  final Map<String, SongModel> _byId;
  final Map<String, List<SongModel>> _byFileName;
  final Map<String, List<SongModel>> _byTitleArtist;

  static Map<String, List<SongModel>> _groupByFileName(List<SongModel> songs) {
    final map = <String, List<SongModel>>{};
    for (final song in songs) {
      final name = BackupService._baseNameLower(song.data);
      if (name.isNotEmpty) {
        map.putIfAbsent(name, () => []).add(song);
      }
    }
    return map;
  }

  static Map<String, List<SongModel>> _groupByTitleArtist(
    List<SongModel> songs,
  ) {
    final map = <String, List<SongModel>>{};
    for (final song in songs) {
      final key = _titleArtistKey(song.title, song.artist ?? '');
      if (key != '|') {
        map.putIfAbsent(key, () => []).add(song);
      }
    }
    return map;
  }

  static String _titleArtistKey(String title, String artist) =>
      '${title.trim().toLowerCase()}|${artist.trim().toLowerCase()}';

  SongModel? _matchByMeta({
    required String fileName,
    required String title,
    required String artist,
  }) {
    if (fileName.isNotEmpty) {
      final candidates = _byFileName[fileName];
      if (candidates != null && candidates.length == 1) {
        return candidates.first;
      }
    }
    final key = _titleArtistKey(title, artist);
    if (key != '|') {
      final candidates = _byTitleArtist[key];
      if (candidates != null && candidates.length == 1) {
        return candidates.first;
      }
    }
    return null;
  }

  bool _matchesMetadata(
    SongModel existing, {
    required String fileName,
    required String title,
    required String artist,
  }) {
    final hasFile = fileName.isNotEmpty;
    final key = _titleArtistKey(title, artist);
    final hasTitleArtist = key != '|';
    if (!hasFile && !hasTitleArtist) return true;
    if (hasFile && BackupService._baseNameLower(existing.data) == fileName) {
      return true;
    }
    if (hasTitleArtist &&
        _titleArtistKey(existing.title, existing.artist ?? '') == key) {
      return true;
    }
    return false;
  }

  String resolveId(String originalId) {
    if (_byId.isEmpty) return originalId;
    final meta = metadata[originalId];
    final existing = _byId[originalId];
    if (existing != null) {
      if (meta == null) return originalId;
      if (_matchesMetadata(
        existing,
        fileName: (meta['fileName'] as String? ?? '').toLowerCase(),
        title: meta['title'] as String? ?? '',
        artist: meta['artist'] as String? ?? '',
      )) {
        return originalId;
      }
    }
    if (meta == null) return originalId;
    final match = _matchByMeta(
      fileName: (meta['fileName'] as String? ?? '').toLowerCase(),
      title: meta['title'] as String? ?? '',
      artist: meta['artist'] as String? ?? '',
    );
    return match != null ? match.id.toString() : originalId;
  }

  List<String> remapFavoriteIds(List<String> ids) {
    final seen = <String>{};
    final result = <String>[];
    for (final id in ids) {
      final resolved = resolveId(id);
      if (seen.add(resolved)) {
        result.add(resolved);
      }
    }
    return result;
  }

  Map<String, int> remapPlayCounts(Map<String, int> counts) {
    final result = <String, int>{};
    counts.forEach((id, count) {
      final resolved = resolveId(id);
      result[resolved] = (result[resolved] ?? 0) + count;
    });
    return result;
  }

  SongModel resolvePlaylistSong(Map<String, dynamic> songMap) {
    final song = SongModel(songMap);
    if (_byId.isEmpty) return song;
    final fileName = BackupService._baseNameLower(song.data);
    final title = song.title;
    final artist = song.artist ?? '';
    final existing = _byId[song.id.toString()];
    if (existing != null &&
        _matchesMetadata(
          existing,
          fileName: fileName,
          title: title,
          artist: artist,
        )) {
      return song;
    }
    final match = _matchByMeta(
      fileName: fileName,
      title: title,
      artist: artist,
    );
    return match ?? song;
  }
}
