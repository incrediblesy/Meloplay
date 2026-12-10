import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playlist_cover_storage.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';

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

    final rawFavorites = json['favoriteIds'];
    if (rawFavorites != null && rawFavorites is! List) {
      throw const FormatException('Invalid favoriteIds format');
    }
    final rawCounts = json['playCounts'];
    if (rawCounts != null && rawCounts is! Map) {
      throw const FormatException('Invalid playCounts format');
    }
    final rawSettings = json['settings'];
    if (rawSettings != null && rawSettings is! Map) {
      throw const FormatException('Invalid settings format');
    }
    final rawPlaylists = json['playlists'];
    if (rawPlaylists != null && rawPlaylists is! List) {
      throw const FormatException('Invalid playlists format');
    }
    final rawMetadata = json['trackMetadata'];
    if (rawMetadata != null && rawMetadata is! Map) {
      throw const FormatException('Invalid trackMetadata format');
    }

    final favList = rawFavorites as List<dynamic>? ?? const [];
    final countsMap = rawCounts as Map<dynamic, dynamic>? ?? const {};
    final settingsMap = rawSettings as Map<dynamic, dynamic>? ?? const {};
    final playlistsList = rawPlaylists as List<dynamic>? ?? const [];
    final metadataMap = rawMetadata as Map<dynamic, dynamic>? ?? const {};

    if (favList.length > BackupService.maxFavoritesCount ||
        countsMap.length > BackupService.maxPlayCountsEntries ||
        playlistsList.length > BackupService.maxPlaylistsCount) {
      throw const FormatException('Backup exceeds maximum supported limits');
    }

    final trackMetadata = <String, Map<String, dynamic>>{};
    for (final entry in metadataMap.entries) {
      if (entry.value is Map<dynamic, dynamic>) {
        trackMetadata[entry.key.toString()] = Map<String, dynamic>.from(
          entry.value as Map<dynamic, dynamic>,
        );
      }
    }

    final playCounts = <String, int>{};
    for (final entry in countsMap.entries) {
      final value = (entry.value as num?)?.toInt() ?? 0;
      if (value >= 0 && value <= 1000000) {
        playCounts[entry.key.toString()] = value;
      }
    }

    return BackupPayload(
      version: version,
      exportedAt: json['exportedAt'] as String? ?? '',
      favoriteIds: favList.map((e) => e.toString()).toList(),
      playCounts: playCounts,
      settings: settingsMap.map((k, v) => MapEntry(k.toString(), v)),
      playlists: playlistsList
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => BackupPlaylist.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      trackMetadata: trackMetadata,
    );
  }
}

class BackupPlaylist {
  const BackupPlaylist({
    required this.name,
    required this.songs,
    this.description = '',
    this.isPinned = false,
    this.pinOrder = 0,
    this.isSmart = false,
    this.smartDefinition,
  });

  final String name;
  final List<Map<String, dynamic>> songs;
  final String description;
  final bool isPinned;
  final int pinOrder;
  final bool isSmart;
  final Map<String, dynamic>? smartDefinition;

  Map<String, dynamic> toJson() => {
    'name': name,
    'songs': songs,
    if (description.isNotEmpty) 'description': description,
    if (isPinned) 'isPinned': true,
    if (isPinned) 'pinOrder': pinOrder,
    if (isSmart) 'isSmart': true,
    if (smartDefinition != null) 'smartDefinition': smartDefinition,
  };

  factory BackupPlaylist.fromJson(Map<String, dynamic> json) {
    final rawSongs = json['songs'] as List<dynamic>? ?? const [];
    final rawSmart = json['smartDefinition'];
    return BackupPlaylist(
      name: (json['name'] as String? ?? '').trim(),
      songs: rawSongs
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(),
      description: (json['description'] as String? ?? '').trim(),
      isPinned: json['isPinned'] == true,
      pinOrder: (json['pinOrder'] as num?)?.toInt() ?? 0,
      isSmart: json['isSmart'] == true,
      smartDefinition: rawSmart is Map<dynamic, dynamic>
          ? Map<String, dynamic>.from(rawSmart)
          : null,
    );
  }
}

enum BackupRestoreMode { merge, replace }

class BackupRestorePreview {
  const BackupRestorePreview({
    required this.playlistsToImport,
    required this.skippedPlaylistsCount,
    required this.matchedFavoritesCount,
    required this.unmatchedFavoritesCount,
    required this.matchedPlayCountsCount,
    required this.unmatchedPlayCountsCount,
    required this.settingsCount,
  });

  final int playlistsToImport;
  final int skippedPlaylistsCount;
  final int matchedFavoritesCount;
  final int unmatchedFavoritesCount;
  final int matchedPlayCountsCount;
  final int unmatchedPlayCountsCount;
  final int settingsCount;

  int get totalUnmatchedCount =>
      unmatchedFavoritesCount + unmatchedPlayCountsCount;
}

class BackupRestoreSummary {
  const BackupRestoreSummary({
    required this.favoritesCount,
    required this.playlistsCount,
    required this.playCountsCount,
    this.unmatchedCount = 0,
    this.skippedPlaylistsCount = 0,
  });

  final int favoritesCount;
  final int playlistsCount;
  final int playCountsCount;
  final int unmatchedCount;
  final int skippedPlaylistsCount;
}

class BackupService {
  BackupService({
    AppStorage? storage,
    PlaylistDB? playlistDb,
    Future<List<SongModel>> Function()? loadLibrarySongs,
    StorageMutationCoordinator? coordinator,
    void Function()? onDataChanged,
  }) : _storage = storage ?? sl<AppStorage>(),
       _playlistDb = playlistDb ?? PlaylistDB(),
       _loadLibrarySongs = loadLibrarySongs ?? _defaultLoadLibrarySongs,
       _coordinator =
           coordinator ??
           (sl.isRegistered<StorageMutationCoordinator>()
               ? sl<StorageMutationCoordinator>()
               : StorageMutationCoordinator()),
       _onDataChanged = onDataChanged;

  final AppStorage _storage;
  final PlaylistDB _playlistDb;
  final Future<List<SongModel>> Function() _loadLibrarySongs;
  final StorageMutationCoordinator _coordinator;
  final void Function()? _onDataChanged;
  final StreamController<void> _restoreCompletedController =
      StreamController<void>.broadcast();

  Stream<void> get restoreCompletedStream => _restoreCompletedController.stream;

  void _emitDataChanged() {
    _onDataChanged?.call();
    if (!_restoreCompletedController.isClosed) {
      _restoreCompletedController.add(null);
    }
  }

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
  static const int maxBackupBytes = 5 * 1024 * 1024;
  static const int maxFavoritesCount = 50000;
  static const int maxPlayCountsEntries = 100000;
  static const int maxPlaylistsCount = 2000;

  static const Set<String> allowedSettingsKeys = {
    HiveBox.themeKey,
    HiveBox.themeModeKey,
    HiveBox.amoledBlackKey,
    HiveBox.dynamicColorKey,
    HiveBox.artworkColorKey,
    HiveBox.customSeedColorKey,
    HiveBox.playerBackgroundSolidKey,
    HiveBox.playerStyleKey,
    HiveBox.floatingMiniPlayerKey,
    HiveBox.showMiniPlayerQueueKey,
    HiveBox.startupDestinationKey,
    HiveBox.lyricsFontScaleKey,
    HiveBox.lyricsCenteredKey,
    HiveBox.onlineLyricsPolicyKey,
    HiveBox.compactDensityKey,
    HiveBox.densityLevelKey,
    HiveBox.playerBackgroundIntensityKey,
    HiveBox.reducedMotionKey,
    HiveBox.localeKey,
    HiveBox.autoUpdateCheckKey,
    HiveBox.homeSectionsOrderKey,
    HiveBox.homeHiddenSectionsKey,
    HiveBox.libraryTabsOrderKey,
    HiveBox.libraryHiddenTabsKey,
    HiveBox.minSongDurationKey,
    HiveBox.minSongSizeKey,
    HiveBox.excludedFoldersKey,
    HiveBox.skipSilenceKey,
    HiveBox.replayGainModeKey,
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
    HiveBox.seekBarShowRemainingKey,
  };

  static const Set<String> _boolSettingKeys = {
    HiveBox.amoledBlackKey,
    HiveBox.dynamicColorKey,
    HiveBox.artworkColorKey,
    HiveBox.playerBackgroundSolidKey,
    HiveBox.floatingMiniPlayerKey,
    HiveBox.showMiniPlayerQueueKey,
    HiveBox.lyricsCenteredKey,
    HiveBox.compactDensityKey,
    HiveBox.reducedMotionKey,
    HiveBox.autoUpdateCheckKey,
    HiveBox.skipSilenceKey,
    HiveBox.equalizerEnabledKey,
    HiveBox.albumsGridViewKey,
    HiveBox.artistsGridViewKey,
    HiveBox.seekBarShowRemainingKey,
  };

  static const Set<String> _stringSettingKeys = {
    HiveBox.themeKey,
    HiveBox.themeModeKey,
    HiveBox.localeKey,
    HiveBox.equalizerPresetKey,
    HiveBox.albumsSortKey,
    HiveBox.artistsSortKey,
    HiveBox.genresSortKey,
    HiveBox.foldersSortKey,
  };

  static const Set<String> _nonNegIntSettingKeys = {
    HiveBox.minSongDurationKey,
    HiveBox.minSongSizeKey,
  };

  /// Validates and filters imported settings against the known schema so
  /// malformed types or out-of-range values can never corrupt Hive storage.
  static Map<String, dynamic> sanitizeSettings(Map<String, dynamic> raw) {
    final clean = <String, dynamic>{};
    for (final entry in raw.entries) {
      final key = entry.key;
      final value = entry.value;
      if (!allowedSettingsKeys.contains(key)) continue;

      if (_boolSettingKeys.contains(key)) {
        if (value is bool) clean[key] = value;
      } else if (_stringSettingKeys.contains(key)) {
        if (value is String && value.length <= 128) clean[key] = value;
      } else if (_nonNegIntSettingKeys.contains(key)) {
        if (value is int && value >= 0 && value <= 100000000) {
          clean[key] = value;
        }
      } else if (key == HiveBox.customSeedColorKey) {
        if (value is int && value >= 0 && value <= 0xFFFFFFFF) {
          clean[key] = value;
        }
      } else if (key == HiveBox.playerStyleKey) {
        if (value is String &&
            (value == 'classic' ||
                value == 'immersive' ||
                value == 'minimal' ||
                value == 'vinyl')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.densityLevelKey) {
        if (value is String &&
            (value == 'compact' ||
                value == 'comfortable' ||
                value == 'spacious')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.playerBackgroundIntensityKey) {
        if (value is num && value.isFinite && value >= 0.0 && value <= 1.0) {
          clean[key] = value.toDouble();
        }
      } else if (key == HiveBox.homeSectionsOrderKey ||
          key == HiveBox.homeHiddenSectionsKey ||
          key == HiveBox.libraryTabsOrderKey ||
          key == HiveBox.libraryHiddenTabsKey) {
        if (value is List &&
            value.length <= 20 &&
            value.every((e) => e is String && e.length <= 64)) {
          clean[key] = List<String>.from(value);
        }
      } else if (key == HiveBox.startupDestinationKey) {
        if (value is String && (value == 'library' || value == 'home')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.lyricsFontScaleKey) {
        if (value is num && value.isFinite && value >= 0.8 && value <= 1.5) {
          clean[key] = value.toDouble();
        }
      } else if (key == HiveBox.onlineLyricsPolicyKey) {
        if (value is String &&
            (value == 'off' || value == 'manual' || value == 'automatic')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.replayGainModeKey) {
        if (value is String &&
            (value == 'off' || value == 'track' || value == 'album')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.excludedFoldersKey) {
        if (value is List &&
            value.length <= 1000 &&
            value.every((e) => e is String && e.length <= 512)) {
          clean[key] = List<String>.from(value);
        }
      } else if (key == HiveBox.equalizerBandsKey) {
        if (value is List &&
            value.length <= 16 &&
            value.every((e) => e is num && e.isFinite && e >= -24 && e <= 24)) {
          clean[key] = value.map((e) => (e as num).toDouble()).toList();
        }
      } else if (key == HiveBox.equalizerCustomPresetsKey) {
        if (value is Map && value.length <= 100) {
          final validPresets = <String, List<double>>{};
          for (final p in value.entries) {
            if (p.key is String &&
                (p.key as String).trim().isNotEmpty &&
                (p.key as String).length <= 64 &&
                p.value is List &&
                (p.value as List).length <= 16 &&
                (p.value as List).every(
                  (v) => v is num && v.isFinite && v >= -24 && v <= 24,
                )) {
              validPresets[p.key as String] = (p.value as List)
                  .map((v) => (v as num).toDouble())
                  .toList();
            }
          }
          clean[key] = validPresets;
        }
      }
    }
    return clean;
  }

  static String encodeBackup(BackupPayload payload) =>
      const JsonEncoder.withIndent('  ').convert(payload.toJson());

  static BackupPayload decodeBackup(String rawJson) {
    if (rawJson.length > maxBackupBytes) {
      throw const FormatException('Backup file exceeds maximum supported size');
    }
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup JSON format');
    }
    return BackupPayload.fromJson(decoded);
  }

  Future<String> exportToJson() => _coordinator.runExclusive(() async {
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
          songs: playlist.isSmart
              ? const []
              : songs.map((s) => Map<String, dynamic>.from(s.getMap)).toList(),
          description: playlist.description,
          isPinned: playlist.isPinned,
          pinOrder: playlist.pinOrder,
          isSmart: playlist.isSmart,
          smartDefinition: playlist.smartDefinition?.toJson(),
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
  });

  Future<File> writeBackupTempFile() async {
    final json = await exportToJson();
    final file = File('${Directory.systemTemp.path}/meloplay_backup.json');
    await file.writeAsString(json);
    return file;
  }

  /// Validates [rawJson] and computes matched/unmatched/skipped counts without
  /// mutating local storage.
  Future<BackupRestorePreview> previewFromJson(
    String rawJson, {
    BackupRestoreMode mode = BackupRestoreMode.merge,
  }) async {
    final payload = decodeBackup(rawJson);
    await _playlistDb.init();

    final librarySongs = await _safeLoadLibrarySongs();
    final remapper = _CrossDeviceSongMatcher(
      librarySongs: librarySongs,
      metadata: payload.trackMetadata,
    );
    final favResult = remapper.remapFavoriteIdsDetailed(payload.favoriteIds);
    final countsResult = remapper.remapPlayCountsDetailed(payload.playCounts);
    final cleanSettings = sanitizeSettings(payload.settings);

    final existing = await _playlistDb.getPlaylists();
    final existingNames = mode == BackupRestoreMode.replace
        ? <String>{}
        : existing.map((p) => p.playlist.toLowerCase()).toSet();
    var playlistsToImport = 0;
    var skippedPlaylists = 0;
    final seenNewNames = <String>{};
    for (final playlist in payload.playlists) {
      final lower = playlist.name.toLowerCase();
      final invalidSmart =
          playlist.isSmart &&
          (playlist.smartDefinition == null ||
              !SmartPlaylistDefinition.fromJson(playlist.smartDefinition!)
                  .isValidDefinition);
      if (playlist.name.isEmpty ||
          invalidSmart ||
          existingNames.contains(lower) ||
          !seenNewNames.add(lower)) {
        skippedPlaylists++;
      } else {
        playlistsToImport++;
      }
    }

    return BackupRestorePreview(
      playlistsToImport: playlistsToImport,
      skippedPlaylistsCount: skippedPlaylists,
      matchedFavoritesCount: favResult.matched.length,
      unmatchedFavoritesCount: favResult.unmatchedCount,
      matchedPlayCountsCount: countsResult.matched.length,
      unmatchedPlayCountsCount: countsResult.unmatchedCount,
      settingsCount: cleanSettings.length,
    );
  }

  /// Recovers any interrupted backup restore left behind after an abrupt
  /// process termination. Idempotent: returns `true` if a pending journal was
  /// found and rolled back to the pre-restore snapshot.
  Future<bool> recoverPendingRestore() => _coordinator.runExclusive(() async {
    final recovered = await _recoverPendingRestoreUnlocked();
    if (recovered) {
      _emitDataChanged();
    }
    return recovered;
  });

  Future<bool> _recoverPendingRestoreUnlocked() async {
    final raw = _storage.getNullable<dynamic>(HiveBox.pendingRestoreJournalKey);
    if (raw is! Map<dynamic, dynamic>) {
      if (raw != null) {
        await _storage.deleteValue(HiveBox.pendingRestoreJournalKey);
      }
      return false;
    }

    await _playlistDb.init();

    final storageSnapshot = raw['storage'];
    if (storageSnapshot is Map<dynamic, dynamic>) {
      for (final entry in storageSnapshot.entries) {
        final key = entry.key.toString();
        if (entry.value == null) {
          await _storage.deleteValue(key);
        } else {
          await _storage.setValue(key, entry.value);
        }
      }
    }

    final playlistSnapshot = raw['playlistSnapshot'];
    if (playlistSnapshot is Map<dynamic, dynamic>) {
      await _playlistDb.restoreRawSnapshotUnlocked(
        Map<String, dynamic>.from(playlistSnapshot),
      );
    } else {
      final playlistsSnapshot = raw['playlists'];
      if (playlistsSnapshot is List<dynamic>) {
        final currentPlaylists = await _playlistDb.getPlaylists();
        for (final p in currentPlaylists) {
          await _playlistDb.deletePlaylistUnlocked(p.id, deleteCover: false);
        }
        for (final item
            in playlistsSnapshot.whereType<Map<dynamic, dynamic>>()) {
          final name = item['name']?.toString() ?? '';
          if (name.isEmpty) continue;
          final restoredId = await _playlistDb
              .createPlaylistWithMetadataUnlocked(name);
          if (restoredId <= 0) continue;
          final songsRaw = item['songs'];
          if (songsRaw is List<dynamic>) {
            for (final songMap in songsRaw.whereType<Map<dynamic, dynamic>>()) {
              await _playlistDb.addToPlaylistUnlocked(
                restoredId,
                SongModel(songMap),
              );
            }
          }
        }
      }
    }

    await _storage.deleteValue(HiveBox.pendingRestoreJournalKey);
    return true;
  }

  /// Restores data from [rawJson].
  /// - [BackupRestoreMode.merge]: unions favorites, merges play counts via max,
  ///   applies validated settings, and imports only non-conflicting playlists.
  /// - [BackupRestoreMode.replace]: replaces favorites and play counts with the
  ///   imported values (even when empty), replaces all existing playlists with
  ///   the imported playlists (with durable pre-restore journal), and applies
  ///   validated settings.
  Future<BackupRestoreSummary> restoreFromJson(
    String rawJson, {
    BackupRestoreMode mode = BackupRestoreMode.merge,
  }) async {
    // Parse, validate, and resolve library identities before acquiring the
    // exclusive storage transaction boundary.
    final payload = decodeBackup(rawJson);
    await _playlistDb.init();

    final librarySongs = await _safeLoadLibrarySongs();
    final remapper = _CrossDeviceSongMatcher(
      librarySongs: librarySongs,
      metadata: payload.trackMetadata,
    );

    final favResult = remapper.remapFavoriteIdsDetailed(payload.favoriteIds);
    final countsResult = remapper.remapPlayCountsDetailed(payload.playCounts);
    final cleanSettings = sanitizeSettings(payload.settings);

    return _coordinator.runExclusive(() async {
      await _recoverPendingRestoreUnlocked();

      // Snapshot affected storage keys + existing playlists into a durable
      // pre-restore journal BEFORE mutating any box so even a process kill
      // mid-restore can be cleanly rolled back on next startup.
      final previousStorage = <String, dynamic>{
        HiveBox.favoriteSongsKey: _storage.getNullable<dynamic>(
          HiveBox.favoriteSongsKey,
        ),
        HiveBox.playCountsKey: _storage.getNullable<dynamic>(
          HiveBox.playCountsKey,
        ),
        for (final key in cleanSettings.keys)
          key: _storage.getNullable<dynamic>(key),
      };

      final existing = await _playlistDb.getPlaylists();
      final preRestorePlaylistSnapshot = await _playlistDb
          .exportRawSnapshotUnlocked();

      await _storage.setValue(HiveBox.pendingRestoreJournalKey, {
        'version': 2,
        'storage': previousStorage,
        'playlistSnapshot': preRestorePlaylistSnapshot,
      });

      int restoredPlaylists = 0;
      int skippedPlaylists = 0;
      int unmatchedPlaylistTracks = 0;
      final deferredCoverCleanup = <String>[];

      try {
        if (mode == BackupRestoreMode.replace) {
          await _storage.setValue(HiveBox.favoriteSongsKey, favResult.matched);
          await _storage.setValue(HiveBox.playCountsKey, countsResult.matched);
        } else {
          if (favResult.matched.isNotEmpty) {
            final finalFavorites = _mergeFavorites(
              _storage.getValue<List<dynamic>>(
                HiveBox.favoriteSongsKey,
                defaultValue: const <String>[],
              ),
              favResult.matched,
            );
            await _storage.setValue(HiveBox.favoriteSongsKey, finalFavorites);
          }

          if (countsResult.matched.isNotEmpty) {
            final finalCounts = _mergePlayCounts(
              _storage.getValue<Map<dynamic, dynamic>>(
                HiveBox.playCountsKey,
                defaultValue: const <String, int>{},
              ),
              countsResult.matched,
            );
            await _storage.setValue(HiveBox.playCountsKey, finalCounts);
          }
        }

        for (final entry in cleanSettings.entries) {
          await _storage.setValue(entry.key, entry.value);
        }

        final existingNames = <String>{};
        if (mode == BackupRestoreMode.replace) {
          for (final oldPlaylist in existing) {
            if (oldPlaylist.coverPath != null &&
                oldPlaylist.coverPath!.isNotEmpty) {
              deferredCoverCleanup.add(oldPlaylist.coverPath!);
            }
            await _playlistDb.deletePlaylistUnlocked(
              oldPlaylist.id,
              deleteCover: false,
            );
          }
        } else {
          existingNames.addAll(existing.map((p) => p.playlist.toLowerCase()));
        }

        for (final playlist in payload.playlists) {
          if (playlist.name.isEmpty ||
              existingNames.contains(playlist.name.toLowerCase())) {
            skippedPlaylists++;
            continue;
          }
          SmartPlaylistDefinition? parsedSmart;
          if (playlist.isSmart) {
            if (playlist.smartDefinition == null) {
              skippedPlaylists++;
              continue;
            }
            parsedSmart = SmartPlaylistDefinition.fromJson(
              playlist.smartDefinition!,
            );
            if (!parsedSmart.isValidDefinition) {
              skippedPlaylists++;
              continue;
            }
          }
          final id = parsedSmart != null
              ? await _playlistDb.createSmartPlaylistUnlocked(
                  playlist.name,
                  parsedSmart,
                  description: playlist.description,
                  isPinned: playlist.isPinned,
                  pinOrder: playlist.pinOrder,
                )
              : await _playlistDb.createPlaylistWithMetadataUnlocked(
                  playlist.name,
                  description: playlist.description,
                  isPinned: playlist.isPinned,
                  pinOrder: playlist.pinOrder,
                );
          if (id > 0) {
            existingNames.add(playlist.name.toLowerCase());
            if (!playlist.isSmart) {
              for (final songMap in playlist.songs) {
                final resolvedSong = remapper.resolvePlaylistSong(songMap);
                if (resolvedSong != null) {
                  await _playlistDb.addToPlaylistUnlocked(id, resolvedSong);
                } else {
                  unmatchedPlaylistTracks++;
                }
              }
            }
            restoredPlaylists++;
          }
        }

        // All mutations succeeded: commit by clearing the recovery journal.
        await _storage.deleteValue(HiveBox.pendingRestoreJournalKey);

        // Defer irreversible cover file deletion until after transaction commit.
        if (deferredCoverCleanup.isNotEmpty) {
          final active = await _playlistDb.getPlaylists();
          final activeCovers = active.map((p) => p.coverPath);
          for (final oldCover in deferredCoverCleanup) {
            await PlaylistCoverStorage.deleteIfUnreferenced(
              oldCover,
              activeCoverPaths: activeCovers,
            );
          }
        }

        _emitDataChanged();
      } catch (_) {
        await _recoverPendingRestoreUnlocked();
        _emitDataChanged();
        rethrow;
      }

      return BackupRestoreSummary(
        favoritesCount: favResult.matched.length,
        playlistsCount: restoredPlaylists,
        playCountsCount: countsResult.matched.length,
        unmatchedCount:
            favResult.unmatchedCount +
            countsResult.unmatchedCount +
            unmatchedPlaylistTracks,
        skippedPlaylistsCount: skippedPlaylists,
      );
    });
  }

  static List<String> _mergeFavorites(
    List<dynamic> existingRaw,
    List<String> incoming,
  ) {
    final merged = <String>[];
    final seen = <String>{};
    for (final e in existingRaw) {
      final id = e.toString();
      if (seen.add(id)) merged.add(id);
    }
    for (final id in incoming) {
      if (seen.add(id)) merged.add(id);
    }
    return merged;
  }

  static Map<String, int> _mergePlayCounts(
    Map<dynamic, dynamic> existingRaw,
    Map<String, int> incoming,
  ) {
    final merged = <String, int>{};
    existingRaw.forEach((k, v) {
      final count = (v as num?)?.toInt() ?? 0;
      if (count > 0) merged[k.toString()] = count;
    });
    incoming.forEach((k, v) {
      final prev = merged[k] ?? 0;
      merged[k] = v > prev ? v : prev;
    });
    return merged;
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

  String? resolveId(String originalId) {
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
      // Colliding ID belongs to a different song on this device: only remap if
      // metadata uniquely identifies the real track; never fall back to the
      // colliding ID.
      final match = _matchByMeta(
        fileName: (meta['fileName'] as String? ?? '').toLowerCase(),
        title: meta['title'] as String? ?? '',
        artist: meta['artist'] as String? ?? '',
      );
      return match?.id.toString();
    }
    if (meta == null) return originalId;
    final match = _matchByMeta(
      fileName: (meta['fileName'] as String? ?? '').toLowerCase(),
      title: meta['title'] as String? ?? '',
      artist: meta['artist'] as String? ?? '',
    );
    return match != null ? match.id.toString() : originalId;
  }

  ({List<String> matched, int unmatchedCount}) remapFavoriteIdsDetailed(
    List<String> ids,
  ) {
    final seen = <String>{};
    final result = <String>[];
    var unmatched = 0;
    for (final id in ids) {
      final resolved = resolveId(id);
      if (resolved == null) {
        unmatched++;
      } else if (seen.add(resolved)) {
        result.add(resolved);
      }
    }
    return (matched: result, unmatchedCount: unmatched);
  }

  ({Map<String, int> matched, int unmatchedCount}) remapPlayCountsDetailed(
    Map<String, int> counts,
  ) {
    final result = <String, int>{};
    var unmatched = 0;
    counts.forEach((id, count) {
      final resolved = resolveId(id);
      if (resolved == null) {
        unmatched++;
      } else {
        result[resolved] = (result[resolved] ?? 0) + count;
      }
    });
    return (matched: result, unmatchedCount: unmatched);
  }

  SongModel? resolvePlaylistSong(Map<String, dynamic> songMap) {
    final song = SongModel(songMap);
    if (_byId.isEmpty) return song;
    final fileName = BackupService._baseNameLower(song.data);
    final title = song.title;
    final artist = song.artist ?? '';
    final existing = _byId[song.id.toString()];
    if (existing != null) {
      if (_matchesMetadata(
        existing,
        fileName: fileName,
        title: title,
        artist: artist,
      )) {
        return song;
      }
      // Colliding ID on this device belongs to a different track.
      return _matchByMeta(fileName: fileName, title: title, artist: artist);
    }
    final match = _matchByMeta(
      fileName: fileName,
      title: title,
      artist: artist,
    );
    return match ?? song;
  }
}
