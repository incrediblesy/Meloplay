import 'dart:convert';
import 'dart:io';

import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
import 'package:meloplay/src/core/services/playlist_db.dart';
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
  });

  final int version;
  final String exportedAt;
  final List<String> favoriteIds;
  final Map<String, int> playCounts;
  final Map<String, dynamic> settings;
  final List<BackupPlaylist> playlists;

  Map<String, dynamic> toJson() => {
    'version': version,
    'exportedAt': exportedAt,
    'favoriteIds': favoriteIds,
    'playCounts': playCounts,
    'settings': settings,
    'playlists': playlists.map((p) => p.toJson()).toList(),
  };

  factory BackupPayload.fromJson(Map<String, dynamic> json) {
    final rawFavorites = json['favoriteIds'] as List<dynamic>? ?? const [];
    final rawCounts = json['playCounts'] as Map<String, dynamic>? ?? const {};
    final rawSettings = json['settings'] as Map<String, dynamic>? ?? const {};
    final rawPlaylists = json['playlists'] as List<dynamic>? ?? const [];

    return BackupPayload(
      version: (json['version'] as num?)?.toInt() ?? 1,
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
          .whereType<Map>()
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
  BackupService({AppStorage? storage, PlaylistDB? playlistDb})
    : _storage = storage ?? sl<AppStorage>(),
      _playlistDb = playlistDb ?? PlaylistDB();

  final AppStorage _storage;
  final PlaylistDB _playlistDb;

  static const int currentVersion = 1;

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
      (key, value) => MapEntry(key.toString(), (value as num).toInt()),
    );

    final settings = <String, dynamic>{
      HiveBox.themeKey: _storage.getNullable<dynamic>(HiveBox.themeKey),
      HiveBox.themeModeKey: _storage.getNullable<dynamic>(HiveBox.themeModeKey),
      HiveBox.amoledBlackKey: _storage.getNullable<dynamic>(
        HiveBox.amoledBlackKey,
      ),
      HiveBox.dynamicColorKey: _storage.getNullable<dynamic>(
        HiveBox.dynamicColorKey,
      ),
      HiveBox.localeKey: _storage.getNullable<dynamic>(HiveBox.localeKey),
      HiveBox.minSongDurationKey: _storage.getNullable<dynamic>(
        HiveBox.minSongDurationKey,
      ),
      HiveBox.minSongSizeKey: _storage.getNullable<dynamic>(
        HiveBox.minSongSizeKey,
      ),
      HiveBox.excludedFoldersKey: _storage.getNullable<dynamic>(
        HiveBox.excludedFoldersKey,
      ),
      HiveBox.skipSilenceKey: _storage.getNullable<dynamic>(
        HiveBox.skipSilenceKey,
      ),
      HiveBox.equalizerEnabledKey: _storage.getNullable<dynamic>(
        HiveBox.equalizerEnabledKey,
      ),
      HiveBox.equalizerBandsKey: _storage.getNullable<dynamic>(
        HiveBox.equalizerBandsKey,
      ),
      HiveBox.equalizerPresetKey: _storage.getNullable<dynamic>(
        HiveBox.equalizerPresetKey,
      ),
    }..removeWhere((_, value) => value == null);

    final playlists = await _playlistDb.getPlaylists();
    final backupPlaylists = <BackupPlaylist>[];
    for (final playlist in playlists) {
      final songs = await _playlistDb.getPlaylistSongs(playlist.id);
      backupPlaylists.add(
        BackupPlaylist(
          name: playlist.playlist,
          songs: songs.map((s) => Map<String, dynamic>.from(s.getMap)).toList(),
        ),
      );
    }

    final payload = BackupPayload(
      version: currentVersion,
      exportedAt: DateTime.now().toIso8601String(),
      favoriteIds: favoriteIds,
      playCounts: playCounts,
      settings: settings,
      playlists: backupPlaylists,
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

    if (payload.favoriteIds.isNotEmpty) {
      await _storage.setValue(HiveBox.favoriteSongsKey, payload.favoriteIds);
    }

    if (payload.playCounts.isNotEmpty) {
      await _storage.setValue(HiveBox.playCountsKey, payload.playCounts);
    }

    const allowedSettingsKeys = {
      HiveBox.themeKey,
      HiveBox.themeModeKey,
      HiveBox.amoledBlackKey,
      HiveBox.dynamicColorKey,
      HiveBox.localeKey,
      HiveBox.minSongDurationKey,
      HiveBox.minSongSizeKey,
      HiveBox.excludedFoldersKey,
      HiveBox.skipSilenceKey,
      HiveBox.equalizerEnabledKey,
      HiveBox.equalizerBandsKey,
      HiveBox.equalizerPresetKey,
    };
    for (final entry in payload.settings.entries) {
      if (allowedSettingsKeys.contains(entry.key)) {
        await _storage.setValue(entry.key, entry.value);
      }
    }

    final existing = await _playlistDb.getPlaylists();
    final existingNames = existing.map((p) => p.playlist.toLowerCase()).toSet();
    int restoredPlaylists = 0;

    for (final playlist in payload.playlists) {
      if (playlist.name.isEmpty ||
          existingNames.contains(playlist.name.toLowerCase())) {
        continue;
      }
      final id = await _playlistDb.createPlaylist(playlist.name);
      if (id > 0) {
        existingNames.add(playlist.name.toLowerCase());
        for (final songMap in playlist.songs) {
          await _playlistDb.addToPlaylist(id, SongModel(songMap));
        }
        restoredPlaylists++;
      }
    }

    return BackupRestoreSummary(
      favoritesCount: payload.favoriteIds.length,
      playlistsCount: restoredPlaylists,
      playCountsCount: payload.playCounts.length,
    );
  }
}
