import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/app_icon_service.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/backup_restore_transaction.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/listening_history_storage.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_transaction.dart';
import 'package:meloplay/src/core/services/storage/playlist_cover_storage.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/services/storage/portable_listening_history.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';

part 'backup_codec.dart';
part 'backup_settings.dart';
part 'backup_song_matcher.dart';

enum BackupRestoreMode { merge, replace }

typedef BackupRestorePreview = ({
  int playlistsToImport,
  int matchedFavoritesCount,
  int totalUnmatchedCount,
});

class BackupRestoreSummary {
  const BackupRestoreSummary({
    required this.favoritesCount,
    required this.playlistsCount,
    required this.playCountsCount,
    required this.unmatchedCount,
    required this.skippedPlaylistsCount,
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
    Future<AppIconVariant?> Function()? readLauncherIcon,
    Future<bool> Function(AppIconVariant)? writeLauncherIcon,
  }) : _storage = storage ?? sl<AppStorage>(),
       _playlistDb = playlistDb ?? PlaylistDB(),
       _loadLibrarySongs = loadLibrarySongs ?? MediaLibrary().querySongs,
       _coordinator =
           coordinator ??
           (sl.isRegistered<StorageMutationCoordinator>()
               ? sl<StorageMutationCoordinator>()
               : StorageMutationCoordinator()),
       _onDataChanged = onDataChanged,
       _readLauncherIcon = readLauncherIcon ?? _readDeviceIcon,
       _writeLauncherIcon = writeLauncherIcon ?? AppIconService.setIcon;

  final AppStorage _storage;
  final PlaylistDB _playlistDb;
  final Future<List<SongModel>> Function() _loadLibrarySongs;
  final StorageMutationCoordinator _coordinator;
  final void Function()? _onDataChanged;
  final Future<AppIconVariant?> Function() _readLauncherIcon;
  final Future<bool> Function(AppIconVariant) _writeLauncherIcon;

  static Future<AppIconVariant?> _readDeviceIcon() async =>
      Platform.isAndroid ? AppIconService.readBackupIcon() : null;

  BackupRestoreTransaction get _transaction => BackupRestoreTransaction(
    _storage,
    _playlistDb,
    writeLauncherIcon: _writeLauncherIcon,
  );

  static const int currentVersion = 3;
  static const int maxBackupBytes = 32 * 1024 * 1024;
  static const int maxFavoritesCount = 50000;
  static const int maxPlayCountsEntries = 100000;
  static const int maxPlaylistsCount = 2000;
  static const int maxTrackMetadataEntries = 300000;

  static const allowedSettingsKeys = HiveBox.backupPreferenceKeys;

  static String _baseNameLower(String path) =>
      path.split(RegExp(r'[/\\]')).last.toLowerCase();

  static String encodeBackup(BackupPayload payload) =>
      _BackupCodec.encodeBackup(payload);

  static BackupPayload decodeBackup(String rawJson) =>
      _BackupCodec.decodeBackup(rawJson);

  Future<String> exportToJson() => _coordinator.runExclusive(() async {
    await _playlistDb.init();
    if (await _recoverStorageUnlocked()) _onDataChanged?.call();
    final references = <String, String>{};

    String reference(String id) => references.putIfAbsent(id, () {
      if (references.length >= maxTrackMetadataEntries) {
        throw const FormatException('Too many track references');
      }
      return '${references.length + 1}';
    });

    final favorites = _storedIds(HiveBox.favoriteSongsKey)
        .map(reference)
        .toList();
    final playCounts = {
      for (final entry in _storedCounts(HiveBox.playCountsKey).entries)
        reference(entry.key): entry.value,
    };
    final history = ListeningHistoryStorage(_storage);
    final lifetime = history.lifetime();
    final daily = history.daily ?? const {};
    final dailySongPlays = <String, Map<String, int>>{
      for (final day in (history.dailySongPlays ?? const {}).entries)
        day.key.toString(): {
          for (final entry in _intMap(day.value).entries)
            reference(entry.key): entry.value,
        },
    };
    final recent = _storedIds(HiveBox.recentlyPlayedSongsKey)
        .map(reference)
        .toList();

    final localLyrics = _readLyrics();
    final lyrics = {
      for (final entry in localLyrics.entries)
        reference(entry.key): entry.value,
    };
    final playlists = <BackupPlaylist>[];
    var artworkBytes = 0;
    for (final playlist in await _playlistDb.getPlaylists()) {
      final cover = await PlaylistCoverStorage.readManagedCover(
        playlist.coverPath,
      );
      if (cover != null &&
          !await PlaylistCoverStorage.validateCoverBytes(cover)) {
        throw const FormatException('Invalid stored playlist artwork');
      }
      artworkBytes += cover?.length ?? 0;
      if (artworkBytes > maxBackupBytes * 3 ~/ 4) {
        throw const BackupTooLarge();
      }
      if (playlist.isSmart && playlist.smartDefinition == null) {
        throw const FormatException('Missing stored smart playlist definition');
      }
      playlists.add(
        BackupPlaylist(
          name: playlist.playlist,
          trackRefs: playlist.isSmart
              ? const []
              : _playlistDb
                    .getStoredSongIds(playlist.id)
                    .map((id) => reference('$id'))
                    .toList(),
          description: playlist.description,
          isPinned: playlist.isPinned,
          pinOrder: playlist.pinOrder,
          smartDefinition: playlist.smartDefinition,
          coverBytes: cover,
        ),
      );
    }

    final tracks = <String, BackupTrack?>{
      for (final reference in references.values) reference: null,
    };
    if (references.isNotEmpty) {
      for (final song in await _loadLibrarySongs()) {
        if (references['${song.id}'] case final String ref) {
          tracks[ref] = BackupTrack.fromSong(song);
        }
      }
    }

    final json = encodeBackup(
      BackupPayload(
        tracks: tracks,
        favoriteIds: favorites,
        playCounts: playCounts,
        settings: {
          for (final key in allowedSettingsKeys)
            if (_storage.getNullable<Object>(key) case final Object value)
              key: value
            else if (key == HiveBox.customSeedColorKey)
              key: null,
        },
        playlists: playlists,
        listeningHistory: PortableListeningHistory.fromJson({
          'lifetimeSeconds': lifetime.seconds,
          'lifetimePlays': math.max(lifetime.plays, _totalPlays(playCounts)),
          'daily': daily,
          'dailySongPlays': dailySongPlays,
          'recentIds': recent,
        }),
        lyrics: lyrics,
        launcherIcon: await _readLauncherIcon(),
      ),
    );
    decodeBackup(json); // Never export a file that cannot be imported.
    return json;
  });

  Future<File> writeBackupTempFile() async {
    final json = await exportToJson();
    final file = File('${Directory.systemTemp.path}/meloplay_backup.json');
    await file.writeAsString(json);
    return file;
  }

  Future<BackupRestorePreview> previewFromJson(
    String rawJson, {
    BackupRestoreMode mode = BackupRestoreMode.merge,
  }) async {
    final (payload, matcher) = await _prepare(rawJson);
    return _coordinator.runExclusive(() async {
      await _playlistDb.init();
      final playlists = _selectedPlaylists(
        payload,
        await _playlistDb.getPlaylists(),
        mode,
      );
      return (
        playlistsToImport: playlists.length,
        matchedFavoritesCount: matcher.remapList(payload.favoriteIds).length,
        totalUnmatchedCount: _countUnmatched(payload, matcher, playlists),
      );
    });
  }

  Future<(BackupPayload, _CrossDeviceSongMatcher)> _prepare(
    String rawJson,
  ) async {
    final payload = decodeBackup(rawJson);
    for (final playlist in payload.playlists) {
      final cover = playlist.coverBytes;
      if (cover != null &&
          !await PlaylistCoverStorage.validateCoverBytes(cover)) {
        throw const FormatException('Invalid playlist artwork');
      }
    }
    final library = payload.tracks.isEmpty
        ? const <SongModel>[]
        : await _loadLibrarySongs();
    return (payload, _CrossDeviceSongMatcher(library, payload.tracks));
  }

  /// Recovers interrupted local restore and playback writes before startup reads.
  Future<bool> recoverPendingRestore() => _coordinator.runExclusive(() async {
    final recovered = await _recoverStorageUnlocked();
    if (recovered) _onDataChanged?.call();
    return recovered;
  });

  Future<bool> _recoverStorageUnlocked() async {
    final backup = await _transaction.recover();
    final playback = await PlaybackActivityTransaction(_storage).recover();
    return backup || playback;
  }

  Future<BackupRestoreSummary> restoreFromJson(
    String rawJson, {
    BackupRestoreMode mode = BackupRestoreMode.merge,
  }) async {
    final (payload, matcher) = await _prepare(rawJson);
    final favorites = matcher.remapList(payload.favoriteIds);
    final counts = matcher.remapCounts(payload.playCounts);
    final replace = mode == BackupRestoreMode.replace;

    return _coordinator.runExclusive(() async {
      await _playlistDb.init();
      await _recoverStorageUnlocked();
      final existing = await _playlistDb.getPlaylists();
      final incoming = _selectedPlaylists(payload, existing, mode);
      final finalPlayCounts = replace
          ? counts
          : _mergeCounts(_storedCounts(HiveBox.playCountsKey), counts);
      final changes = <String, Object?>{
        HiveBox.favoriteSongsKey: replace
            ? favorites
            : _union(_storedIds(HiveBox.favoriteSongsKey), favorites),
        HiveBox.playCountsKey: finalPlayCounts,
        ..._listeningChanges(
          payload.listeningHistory,
          matcher,
          replace,
          trackPlayTotal: _totalPlays(finalPlayCounts),
        ),
        ..._settingsChanges(payload.settings, replace),
        ..._lyricsChanges(payload.lyrics, matcher, replace),
      };
      final desiredIcon = payload.launcherIcon;
      final currentIcon = desiredIcon == null
          ? null
          : await _readLauncherIcon();
      final changeIcon = currentIcon != null && currentIcon != desiredIcon;
      final transaction = _transaction;
      await transaction.begin(
        changes.keys,
        launcherIcon: changeIcon ? currentIcon : null,
      );
      try {
        for (final entry in changes.entries) {
          if (entry.value == null) {
            await _storage.deleteValue(entry.key);
          } else {
            await _storage.setValue(entry.key, entry.value);
          }
        }
        if (replace) {
          for (final playlist in existing) {
            await _playlistDb.deletePlaylistUnlocked(
              playlist.id,
              deleteCover: false,
            );
          }
        }
        for (final playlist in incoming) {
          await _restorePlaylist(playlist, matcher, transaction);
        }
        if (changeIcon && !await _writeLauncherIcon(desiredIcon!)) {
          throw StateError('Could not restore launcher icon');
        }
        await transaction.commit();
      } catch (_) {
        await transaction.recover();
        _onDataChanged?.call();
        rethrow;
      }
      _onDataChanged?.call();
      if (replace && existing.any((playlist) => playlist.coverPath != null)) {
        final active = (await _playlistDb.getPlaylists()).map(
          (playlist) => playlist.coverPath,
        );
        for (final playlist in existing) {
          await PlaylistCoverStorage.deleteIfUnreferenced(
            playlist.coverPath,
            activeCoverPaths: active,
          );
        }
      }
      return BackupRestoreSummary(
        favoritesCount: favorites.length,
        playlistsCount: incoming.length,
        playCountsCount: counts.length,
        unmatchedCount: _countUnmatched(payload, matcher, incoming),
        skippedPlaylistsCount: payload.playlists.length - incoming.length,
      );
    });
  }

  Future<void> _restorePlaylist(
    BackupPlaylist playlist,
    _CrossDeviceSongMatcher matcher,
    BackupRestoreTransaction transaction,
  ) async {
    final cover = playlist.coverBytes;
    final coverPath = cover == null
        ? null
        : await PlaylistCoverStorage.writeValidatedCover(
            cover,
            beforeWrite: transaction.trackCover,
          );
    if (cover != null && coverPath == null) {
      throw StateError('Could not write playlist artwork');
    }
    final definition = playlist.smartDefinition;
    if (definition != null) {
      await _playlistDb.createSmartPlaylistUnlocked(
        playlist.name,
        definition,
        description: playlist.description,
        isPinned: playlist.isPinned,
        pinOrder: playlist.pinOrder,
        coverPath: coverPath,
      );
      return;
    }
    final id = await _playlistDb.createPlaylistWithMetadataUnlocked(
      playlist.name,
      description: playlist.description,
      isPinned: playlist.isPinned,
      pinOrder: playlist.pinOrder,
      coverPath: coverPath,
    );
    await _playlistDb.addSongIdsUnlocked(
      id,
      playlist.trackRefs
          .map((ref) => matcher.idsByReference[ref])
          .whereType<int>(),
    );
  }

  static List<BackupPlaylist> _selectedPlaylists(
    BackupPayload payload,
    List<Playlist> existing,
    BackupRestoreMode mode,
  ) {
    final names = {
      if (mode == BackupRestoreMode.merge)
        for (final playlist in existing) playlist.playlist.trim().toLowerCase(),
    };
    // Replace preserves the original playlists, including any duplicate names.
    return mode == BackupRestoreMode.replace
        ? payload.playlists
        : payload.playlists
              .where(
                (playlist) =>
                    !names.contains(playlist.name.trim().toLowerCase()),
              )
              .toList();
  }

  static int _countUnmatched(
    BackupPayload payload,
    _CrossDeviceSongMatcher matcher,
    List<BackupPlaylist> playlists,
  ) => matcher.unmatched({
    ...payload.favoriteIds,
    ...payload.playCounts.keys,
    ...payload.listeningHistory.recentIds,
    for (final day in payload.listeningHistory.dailySongPlays.values)
      ...day.keys,
    ...payload.lyrics.keys,
    for (final playlist in playlists) ...playlist.trackRefs,
  });

  Map<String, Object?> _settingsChanges(
    Map<String, Object?> incoming,
    bool replace,
  ) {
    final changes = {
      if (replace)
        for (final key in allowedSettingsKeys) key: null,
      ...incoming,
    };
    if (incoming[HiveBox.equalizerCustomPresetsKey]
        case final Map<Object?, Object?> presets when !replace) {
      changes[HiveBox.equalizerCustomPresetsKey] = {
        ...?_storage.getNullable<Map<Object?, Object?>>(
          HiveBox.equalizerCustomPresetsKey,
        ),
        ...presets,
      };
    }
    return changes;
  }

  Map<String, BackupLyrics> _readLyrics() {
    final ids = {
      for (final prefix in [
        HiveBox.lyricsOverridePrefix,
        HiveBox.lyricsOffsetPrefix,
      ])
        for (final key in _storage.keysWithPrefix(prefix))
          key.substring(prefix.length),
    };
    final lyrics = <String, BackupLyrics>{};
    for (final id in ids) {
      final text = _storage.getNullable<String>(
        '${HiveBox.lyricsOverridePrefix}$id',
      );
      final offset = _storage.getNullable<int>(
        '${HiveBox.lyricsOffsetPrefix}$id',
      );
      if (text != null || offset != null) {
        lyrics[id] = BackupLyrics(text: text, offsetMs: offset);
      }
    }
    return lyrics;
  }

  Map<String, Object?> _lyricsChanges(
    Map<String, BackupLyrics> lyrics,
    _CrossDeviceSongMatcher matcher,
    bool replace,
  ) {
    final changes = <String, Object?>{
      if (replace)
        for (final prefix in [
          HiveBox.lyricsOverridePrefix,
          HiveBox.lyricsOffsetPrefix,
        ])
          for (final key in _storage.keysWithPrefix(prefix)) key: null,
    };
    for (final entry in lyrics.entries) {
      final id = matcher.idsByReference[entry.key];
      if (id == null) continue;
      final lyric = entry.value;
      if (lyric.text != null) {
        changes['${HiveBox.lyricsOverridePrefix}$id'] = lyric.text;
      }
      if (lyric.offsetMs != null) {
        changes['${HiveBox.lyricsOffsetPrefix}$id'] = lyric.offsetMs;
      }
    }
    return changes;
  }

  Map<String, Object> _listeningChanges(
    PortableListeningHistory incoming,
    _CrossDeviceSongMatcher matcher,
    bool replace, {
    required int trackPlayTotal,
  }) {
    final trackDays = {
      for (final day in incoming.dailySongPlays.entries)
        day.key: matcher.remapCounts(day.value),
    }..removeWhere((_, counts) => counts.isEmpty);
    final recent = matcher.remapList(incoming.recentIds);
    if (replace) {
      return {
        HiveBox.listeningStatsKey: incoming.daily,
        HiveBox.dailySongPlaysKey: trackDays,
        HiveBox.lifetimeListeningSecondsKey: incoming.lifetimeSeconds,
        HiveBox.lifetimeListeningPlaysKey: math.max(
          incoming.lifetimePlays,
          trackPlayTotal,
        ),
        HiveBox.recentlyPlayedSongsKey: recent,
      };
    }
    final existing = ListeningHistoryStorage(_storage);
    final lifetime = existing.lifetime();
    final daily = _mergeDays(existing.daily, incoming.daily);
    final dailyTotals = ListeningStatsTracker.summarize(
      daily,
      ListeningStatsPeriod.allTime,
    );
    return {
      HiveBox.listeningStatsKey: daily,
      HiveBox.dailySongPlaysKey: _mergeDays(existing.dailySongPlays, trackDays),
      HiveBox.lifetimeListeningSecondsKey: math.max(
        dailyTotals.listeningDuration.inSeconds,
        math.max(lifetime.seconds, incoming.lifetimeSeconds),
      ),
      HiveBox.lifetimeListeningPlaysKey: math.max(
        math.max(dailyTotals.plays, trackPlayTotal),
        math.max(lifetime.plays, incoming.lifetimePlays),
      ),
      HiveBox.recentlyPlayedSongsKey: _union(
        _storedIds(HiveBox.recentlyPlayedSongsKey),
        recent,
      ).take(50).toList(),
    };
  }

  static Map<String, Map<String, int>> _mergeDays(
    Map<dynamic, dynamic>? existing,
    Map<String, Map<String, int>> incoming,
  ) {
    final dates = {
      ...?existing?.keys.whereType<String>().where(
        (day) => ListeningStatsTracker.parseDayKey(day) != null,
      ),
      ...incoming.keys,
    }.toList()..sort((a, b) => b.compareTo(a));
    return {
      for (final date in dates.take(ListeningStatsTracker.maxRetainedDays))
        date: _mergeCounts(
          _intMap(existing?[date]),
          incoming[date] ?? const {},
        ),
    };
  }

  List<String> _storedIds(String key) =>
      (_storage.getNullable<List<dynamic>>(key) ?? const [])
          .map((id) => id.toString())
          .toList();

  Map<String, int> _storedCounts(String key) =>
      _intMap(_storage.getNullable<Map<dynamic, dynamic>>(key));

  static Map<String, int> _intMap(Object? raw) => {
    if (raw is Map)
      for (final entry in raw.entries)
        if (entry.value case final num value when value.isFinite && value >= 0)
          entry.key.toString(): value.toInt(),
  };

  static List<String> _union(List<String> first, List<String> second) =>
      {...first, ...second}.toList();

  static int _totalPlays(Map<String, int> counts) =>
      counts.values.fold(0, (total, count) => total + count);

  static Map<String, int> _mergeCounts(
    Map<String, int> first,
    Map<String, int> second,
  ) => {
    ...first,
    for (final entry in second.entries)
      entry.key: math.max(first[entry.key] ?? 0, entry.value),
  };
}
