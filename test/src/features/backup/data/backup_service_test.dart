import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/platform/app_icon_service.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/backup/data/backup_restore_transaction.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_cover_storage.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/features/backup/data/portable_listening_history.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';

const _emptyHistory = PortableListeningHistory(
  lifetimeSeconds: 0,
  lifetimePlays: 0,
  daily: {},
  dailySongPlays: {},
  recentIds: [],
);
const _emptyBackup = BackupPayload(
  tracks: {},
  favoriteIds: [],
  playCounts: {},
  settings: {},
  playlists: [],
  listeningHistory: _emptyHistory,
  lyrics: {},
);
const _smart = SmartPlaylistDefinition(
  rules: [
    SmartPlaylistRule(
      field: SmartRuleField.isFavorite,
      operator: SmartRuleOperator.isTrue,
    ),
  ],
  sortBy: SmartSortBy.playCountDesc,
  limit: 25,
);
const _recording = BackupTrack(
  'Recording',
  'Artist',
  'recording.mp3',
  durationMs: 180000,
);
final _cover = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

SongModel _song(
  int id, {
  String title = 'Recording',
  String file = 'recording.mp3',
  int duration = 180000,
}) => SongModel({
  '_id': id,
  'title': title,
  'artist': 'Artist',
  '_data': '/device-private/Music/$file',
  '_uri': 'content://device-private/$id',
  'duration': duration,
});

String _backup({
  Map<String, BackupTrack?> tracks = const {},
  List<String> favorites = const [],
  Map<String, int> counts = const {},
  Map<String, Object?> settings = const {},
  List<BackupPlaylist> playlists = const [],
  Map<String, BackupLyrics> lyrics = const {},
  PortableListeningHistory history = _emptyHistory,
  AppIconVariant? icon,
}) => BackupService.encodeBackup(
  BackupPayload(
    tracks: tracks,
    favoriteIds: favorites,
    playCounts: counts,
    settings: settings,
    playlists: playlists,
    listeningHistory: history,
    lyrics: lyrics,
    launcherIcon: icon,
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late _Device target;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('meloplay_backup');
    Hive.init(temp.path);
    PlaylistCoverStorage.testBaseDirectoryOverride = temp;
    target = await _Device.open('target');
  });

  tearDown(() async {
    PlaylistCoverStorage.testBaseDirectoryOverride = null;
    await Hive.close();
    await temp.delete(recursive: true);
  });

  test('only the canonical version is accepted; unsupported versions cannot replace data', () async {
    await target.storage.setValue(HiveBox.favoriteSongsKey, ['9']);
    for (final version in [null, 1, 2, 4, '3', 3.0]) {
      final json = jsonEncode({..._emptyBackup.toJson(), 'version': version});
      expect(
        () => BackupService.decodeBackup(json),
        throwsA(isA<UnsupportedBackupVersion>()),
      );
      await expectLater(
        target.service.restoreFromJson(json, mode: BackupRestoreMode.replace),
        throwsA(isA<UnsupportedBackupVersion>()),
      );
    }
    expect(
      () => BackupService.decodeBackup('{}'),
      throwsA(isA<UnsupportedBackupVersion>()),
    );
    expect(() => BackupService.decodeBackup('[1, 2]'), throwsFormatException);
    expect(target.storage.getNullable<Object>(HiveBox.favoriteSongsKey), ['9']);
    expect(
      target.storage.getNullable<Object>(HiveBox.pendingRestoreJournalKey),
      isNull,
    );
  });

  test(
    'unresolved startup journal blocks mutations until recovery retry succeeds',
    () async {
      await target.storage.setValue(HiveBox.pendingPlaybackJournalKey, {
        'recoveredValue': 'complete',
      });
      target.storage.failKey = 'recoveredValue';
      target.coordinator.blockMutationsForRecovery();

      await expectLater(
        target.service.recoverPendingRestore(),
        throwsStateError,
      );
      await expectLater(
        target.storage.setValue(HiveBox.localeKey, 'es'),
        throwsStateError,
      );
      expect(
        target.storage.getNullable<Object>(HiveBox.pendingPlaybackJournalKey),
        isNotNull,
      );

      expect(await target.service.recoverPendingRestore(), isTrue);
      expect(target.storage.getNullable<String>('recoveredValue'), 'complete');
      expect(
        target.storage.getNullable<Object>(HiveBox.pendingPlaybackJournalKey),
        isNull,
      );
      await target.storage.setValue(HiveBox.localeKey, 'es');
    },
  );

  test(
    'merge restore preserves local custom seed when backup has none',
    () async {
      await target.storage.setValue(HiveBox.customSeedColorKey, 0xFFAABBCC);
      final json = _backup(
        tracks: {'1': _recording},
        favorites: ['1'],
        settings: {HiveBox.customSeedColorKey: null},
      );
      await target.service.restoreFromJson(json, mode: BackupRestoreMode.merge);
      expect(
        target.storage.getNullable<int>(HiveBox.customSeedColorKey),
        0xFFAABBCC,
      );
    },
  );

  test('every persistent Hive preference has a canonical representation', () {
    final settings = <String, Object>{
      HiveBox.themeKey: 'violet',
      HiveBox.themeModeKey: 2,
      HiveBox.amoledBlackKey: true,
      HiveBox.dynamicColorKey: false,
      HiveBox.artworkColorKey: true,
      HiveBox.customSeedColorKey: 0xFFAABBCC,
      HiveBox.playerBackgroundSolidKey: true,
      HiveBox.playerStyleKey: 'vinyl',
      HiveBox.floatingMiniPlayerKey: true,
      HiveBox.showMiniPlayerQueueKey: true,
      HiveBox.startupDestinationKey: 'home',
      HiveBox.lyricsFontScaleKey: 1.2,
      HiveBox.lyricsCenteredKey: true,
      HiveBox.onlineLyricsPolicyKey: 'manual',
      HiveBox.compactDensityKey: true,
      HiveBox.densityLevelKey: 'compact',
      HiveBox.playerBackgroundIntensityKey: 0.3,
      HiveBox.reducedMotionKey: true,
      HiveBox.localeKey: 'es',
      HiveBox.autoUpdateCheckKey: false,
      HiveBox.homeSectionsOrderKey: ['activity'],
      HiveBox.homeHiddenSectionsKey: ['recentAlbums'],
      HiveBox.libraryTabsOrderKey: ['songs'],
      HiveBox.libraryHiddenTabsKey: ['genres'],
      HiveBox.minSongDurationKey: 30,
      HiveBox.minSongSizeKey: 42,
      HiveBox.excludedFoldersKey: ['/Music/Excluded'],
      HiveBox.shuffleModeKey: true,
      HiveBox.loopModeKey: 2,
      HiveBox.skipSilenceKey: true,
      HiveBox.replayGainModeKey: 'album',
      HiveBox.equalizerEnabledKey: true,
      HiveBox.equalizerBandsKey: [1.0, 0.0, 2.0, 0.0, -1.0],
      HiveBox.equalizerPresetKey: 'Custom',
      HiveBox.equalizerCustomPresetsKey: {
        'Custom': [1.0, 0.0, 2.0, 0.0, -1.0],
      },
      HiveBox.albumsSortKey: 3,
      HiveBox.songSortTypeKey: 4,
      HiveBox.songOrderTypeKey: 1,
      HiveBox.albumsGridViewKey: true,
      HiveBox.artistsSortKey: 2,
      HiveBox.artistsGridViewKey: true,
      HiveBox.genresSortKey: 1,
      HiveBox.foldersSortKey: 1,
      HiveBox.seekBarShowRemainingKey: true,
    };
    expect(settings.keys.toSet(), HiveBox.backupPreferenceKeys);
    expect(
      BackupService.decodeBackup(_backup(settings: settings)).settings,
      settings,
    );
  });

  test('requires bounded typed sections, valid smart rules and existing file-local references', () {
    final canonical = _emptyBackup.toJson();
    final invalid = <Map<String, Object?>>[
      {
        'playCounts': {'1': null},
      },
      {
        'favoriteIds': [1],
      },
      {
        'favoriteIds': ['1'],
      },
      {
        'tracks': {
          '1': {'title': 'A', 'artist': 'B', 'fileName': '/private/file'},
        },
      },
      {
        'settings': {HiveBox.amoledBlackKey: 'true'},
      },
      {
        'settings': {HiveBox.pendingRestoreJournalKey: <String, Object?>{}},
      },
      {
        'settings': {
          HiveBox.equalizerCustomPresetsKey: {
            'Bad': [999],
          },
        },
      },
      {
        'lyrics': {
          '1': {'text': false},
        },
      },
      {
        'listeningHistory': {
          ..._emptyHistory.toJson(),
          'daily': {
            '2026-02-31': {'seconds': 1, 'plays': 1},
          },
        },
      },
      {
        'listeningHistory': {..._emptyHistory.toJson(), 'lifetimeSeconds': -1},
      },
      {'launcherIcon': 'unknown'},
      {
        'playlists': [
          {
            ...const BackupPlaylist(name: 'A', trackRefs: []).toJson(),
            'isPinned': 1,
          },
        ],
      },
      {
        'playlists': [
          {
            ...const BackupPlaylist(name: 'A', trackRefs: []).toJson(),
            'cover': 'bm90IGFuIGltYWdl',
          },
        ],
      },
      {
        'playlists': [
          {
            ...const BackupPlaylist(name: 'A', trackRefs: []).toJson(),
            'smartDefinition': {
              ..._smart.toJson(),
              'rules': [
                {'field': 'isFavorite', 'operator': 'isTrue', 'value': true},
              ],
            },
          },
        ],
      },
    ];
    for (final change in invalid) {
      expect(
        () => BackupService.decodeBackup(jsonEncode({...canonical, ...change})),
        throwsFormatException,
        reason: change.toString(),
      );
    }
    final missing = Map<String, Object?>.of(canonical)
      ..remove('listeningHistory');
    expect(
      () => BackupService.decodeBackup(jsonEncode(missing)),
      throwsFormatException,
    );
    final oversized = 'é' * (BackupService.maxBackupBytes ~/ 2 + 1);
    expect(() => BackupService.decodeBackup(oversized), throwsFormatException);
  });

  test('version 3 round-trips playlists, lyrics, activity and preferences without device state', () async {
    final source = await _Device.open('source');
    source.library = [
      _song(301),
      _song(302, title: 'Second', file: 'second.mp3'),
    ];
    target.library = [
      _song(301, title: 'Wrong', duration: 90000),
      _song(42, file: 'renamed.mp3'),
      _song(43, title: 'Second', file: 'second.mp3'),
    ];
    source.icon = AppIconVariant.midnight;
    final originalCover = (await PlaylistCoverStorage.importCoverBytes(
      _cover,
    ))!;
    final manual = await source.db.createPlaylistWithMetadata(
      'Road Trip',
      description: 'Late night drive',
      coverPath: originalCover,
      isPinned: true,
      pinOrder: 2,
    );
    for (final id in [302, 999, 301]) {
      await source.db.addToPlaylist(manual, _song(id));
    }
    await source.db.createSmartPlaylist(
      'Top Favorites',
      _smart,
      description: 'Automatic',
      isPinned: true,
      pinOrder: 1,
    );
    final today = ListeningStatsTracker.dayKey(DateTime.now());
    final sourceState = <String, Object>{
      HiveBox.favoriteSongsKey: ['301', '999'],
      HiveBox.recentlyPlayedSongsKey: ['302', '301'],
      HiveBox.playCountsKey: {'301': 80},
      HiveBox.listeningStatsKey: {
        today: {'seconds': 80, 'plays': 5},
      },
      HiveBox.dailySongPlaysKey: {
        today: {'301': 3, '302': 2},
      },
      HiveBox.lifetimeListeningSecondsKey: 12345,
      HiveBox.lifetimeListeningPlaysKey: 123,
      LyricsResolver.userOverrideKey(301): '[00:01.00]User text',
      '${HiveBox.lyricsOffsetPrefix}302': -500,
      HiveBox.themeModeKey: 2,
      HiveBox.dynamicColorKey: true,
      HiveBox.localeKey: 'ru',
      HiveBox.playerStyleKey: 'vinyl',
      HiveBox.playerBackgroundIntensityKey: 0.3,
      HiveBox.albumsSortKey: 3,
      HiveBox.songSortTypeKey: SongSortField.dateAdded.index,
      HiveBox.shuffleModeKey: true,
      HiveBox.loopModeKey: 2,
      HiveBox.equalizerPresetKey: 'My preset',
      HiveBox.equalizerCustomPresetsKey: {
        'My preset': [1.0, 0.5, 0.0, 0.5, 1.0],
      },
    };
    for (final entry in sourceState.entries) {
      await source.storage.setValue(entry.key, entry.value);
    }
    await source.storage.setValue(
      LyricsResolver.onlineCacheKey(301),
      'cached lyrics secret',
    );
    await source.storage.setValue(HiveBox.searchHistoryKey, [
      'recent query secret',
    ]);
    await source.storage.setValue(HiveBox.lastPlayedPositionMsKey, 1234);
    await source.storage.setValue('diagnosticLog', 'diagnostic secret');
    await source.storage.setValue(
      '${HiveBox.playbackReceiptPrefix}receipt',
      true,
    );
    await target.storage.setValue(HiveBox.customSeedColorKey, 0xFFAABBCC);
    await target.storage.setValue(
      LyricsResolver.userOverrideKey(301),
      'Old override',
    );
    await target.storage.setValue(
      LyricsResolver.onlineCacheKey(42),
      'Existing cache',
    );

    final json = await source.service.exportToJson();
    for (final excluded in [
      'device-private',
      originalCover,
      '"301"',
      '"302"',
      '"999"',
      'cached lyrics secret',
      'recent query secret',
      'diagnostic secret',
      'receipt',
      HiveBox.lastPlayedPositionMsKey,
    ]) {
      expect(json, isNot(contains(excluded)));
    }
    expect(BackupService.decodeBackup(json).tracks['1']?.title, 'Recording');
    final preview = await target.service.previewFromJson(
      json,
      mode: BackupRestoreMode.replace,
    );
    expect(
      preview.totalUnmatchedCount,
      1,
    ); // The same missing track appears twice.
    expect(preview.playlistsToImport, 2);
    final restored = await target.service.restoreFromJson(
      json,
      mode: BackupRestoreMode.replace,
    );
    expect(restored.unmatchedCount, 1);
    expect(target.icon, AppIconVariant.midnight);
    expect(target.storage.getNullable<Object>(HiveBox.favoriteSongsKey), [
      '42',
    ]);
    expect(target.storage.getNullable<Object>(HiveBox.playCountsKey), {
      '42': 80,
    });
    expect(target.storage.getNullable<Object>(HiveBox.recentlyPlayedSongsKey), [
      '43',
      '42',
    ]);
    expect(target.storage.getNullable<Object>(HiveBox.dailySongPlaysKey), {
      today: {'42': 3, '43': 2},
    });
    expect(
      target.storage.getNullable<Object>(HiveBox.listeningStatsKey),
      sourceState[HiveBox.listeningStatsKey],
    );
    expect(
      target.storage.getNullable<Object>(HiveBox.lifetimeListeningSecondsKey),
      12345,
    );
    expect(
      target.storage.getNullable<Object>(HiveBox.lifetimeListeningPlaysKey),
      123,
    );
    expect(
      target.storage.getNullable<String>(LyricsResolver.userOverrideKey(42)),
      '[00:01.00]User text',
    );
    final lyrics = await LyricsResolver(storage: target.storage)
        .resolve(_song(42));
    expect(lyrics.sourceType, LyricsSourceType.userOverride);
    expect(
      target.storage.getNullable<int>('${HiveBox.lyricsOffsetPrefix}43'),
      -500,
    );
    expect(
      target.storage.getNullable<String>(LyricsResolver.userOverrideKey(301)),
      isNull,
    );
    expect(
      target.storage.getNullable<String>(LyricsResolver.onlineCacheKey(42)),
      'Existing cache',
    );
    expect(target.storage.getNullable<int>(HiveBox.customSeedColorKey), isNull);
    for (final key in BackupService.allowedSettingsKeys.intersection(
      sourceState.keys.toSet(),
    )) {
      expect(
        target.storage.getNullable<Object>(key),
        sourceState[key],
        reason: key,
      );
    }

    final playlists = await target.db.getPlaylists();
    final roadTrip = playlists.singleWhere((playlist) => !playlist.isSmart);
    final smart = playlists.singleWhere((playlist) => playlist.isSmart);
    expect(roadTrip.description, 'Late night drive');
    expect(roadTrip.isPinned, isTrue);
    expect(roadTrip.pinOrder, 2);
    expect(target.db.getStoredSongIds(roadTrip.id), [43, 42]);
    expect(roadTrip.coverPath, isNot(originalCover));
    expect(await File(roadTrip.coverPath!).readAsBytes(), _cover);
    expect(smart.description, 'Automatic');
    expect(smart.pinOrder, 1);
    expect(smart.smartDefinition?.toJson(), _smart.toJson());
    await target.service.restoreFromJson(json);
    expect(await target.db.getPlaylists(), hasLength(2));
    expect(
      target.storage.getNullable<Object>(HiveBox.lifetimeListeningSecondsKey),
      12345,
    );
  });

  test('merge keeps unrelated local data and does not fall back to colliding or ambiguous IDs', () async {
    target.library = [_song(1, title: 'Other'), _song(42), _song(43)];
    await target.storage.setValue(HiveBox.favoriteSongsKey, ['99']);
    await target.storage.setValue(HiveBox.playCountsKey, {'99': 20});
    await target.storage.setValue(HiveBox.equalizerCustomPresetsKey, {
      'Local': [0.0],
    });
    await target.storage.setValue(
      LyricsResolver.userOverrideKey(99),
      'Local lyrics',
    );
    final existing = await target.db.createPlaylist('Keep');
    final json = _backup(
      tracks: {
        '1': _recording,
        '2': const BackupTrack('Other', 'Artist', 'recording.mp3'),
      },
      favorites: ['1', '2'],
      counts: {'1': 40, '2': 9},
      settings: {
        HiveBox.equalizerCustomPresetsKey: {
          'Incoming': [1.0],
        },
      },
      playlists: const [
        BackupPlaylist(name: 'Keep', trackRefs: ['1']),
      ],
      lyrics: const {'1': BackupLyrics(text: 'Ambiguous')},
    );
    final summary = await target.service.restoreFromJson(json);
    expect(summary.unmatchedCount, 1);
    expect(summary.skippedPlaylistsCount, 1);
    expect(target.storage.getNullable<Object>(HiveBox.favoriteSongsKey), [
      '99',
      '1',
    ]);
    expect(target.storage.getNullable<Object>(HiveBox.playCountsKey), {
      '99': 20,
      '1': 9,
    });
    expect(
      target.storage.getNullable<Object>(HiveBox.equalizerCustomPresetsKey),
      {
        'Local': [0.0],
        'Incoming': [1.0],
      },
    );
    expect(
      target.storage.getNullable<String>(LyricsResolver.userOverrideKey(99)),
      'Local lyrics',
    );
    expect(
      target.storage.getNullable<String>(LyricsResolver.userOverrideKey(1)),
      isNull,
    );
    expect((await target.db.getPlaylists()).single.id, existing);
    await target.service.restoreFromJson(
      _backup(),
      mode: BackupRestoreMode.replace,
    );
    expect(
      target.storage.getNullable<Object>(HiveBox.favoriteSongsKey),
      isEmpty,
    );
    expect(target.storage.getNullable<Object>(HiveBox.playCountsKey), isEmpty);
    expect(
      target.storage.getNullable<Object>(HiveBox.listeningStatsKey),
      isEmpty,
    );
    expect(
      target.storage.getNullable<String>(LyricsResolver.userOverrideKey(99)),
      isNull,
    );
    expect(await target.db.getPlaylists(), isEmpty);
  });

  test('even header-valid corrupted artwork fails before Replace writes or journals', () async {
    final corrupt = Uint8List.fromList(_cover);
    for (var index = 41; index < 49; index++) {
      corrupt[index] ^= 0xFF;
    }
    expect(PlaylistCoverStorage.hasValidImageBounds(corrupt), isTrue);
    await target.storage.setValue(HiveBox.favoriteSongsKey, ['9']);
    final playlistId = await target.db.createPlaylist('Keep');
    final attempted = _backup(
      playlists: [
        BackupPlaylist(name: 'Corrupt', trackRefs: [], coverBytes: corrupt),
      ],
    );
    final writes = target.storage.writes;
    await expectLater(
      target.service.restoreFromJson(
        attempted,
        mode: BackupRestoreMode.replace,
      ),
      throwsFormatException,
    );
    expect(target.storage.writes, writes);
    expect((await target.db.getPlaylists()).single.id, playlistId);
  });

  test('partial storage failure rolls back before playlist changes', () async {
    await target.storage.setValue(HiveBox.favoriteSongsKey, ['9']);
    final id = await target.db.createPlaylist('Keep');
    target.storage.failKey = HiveBox.playCountsKey;
    final json = _backup(
      playlists: const [BackupPlaylist(name: 'New', trackRefs: [])],
    );
    await expectLater(
      target.service.restoreFromJson(json, mode: BackupRestoreMode.replace),
      throwsStateError,
    );
    expect(target.storage.getNullable<Object>(HiveBox.favoriteSongsKey), ['9']);
    expect(
      target.storage.getNullable<Object>(HiveBox.pendingRestoreJournalKey),
      isNull,
    );
    expect((await target.db.getPlaylists()).single.id, id);
  });

  test(
    'unconfirmed rollback journal cleanup blocks mutations until recovery',
    () async {
      await target.storage.setValue(HiveBox.localeKey, 'en');
      target.storage.failKey = HiveBox.playCountsKey;
      target.storage.failDeleteKey = HiveBox.pendingRestoreJournalKey;
      final json = _backup(
        tracks: {'1': _recording},
        settings: {HiveBox.localeKey: 'ru'},
        counts: const {'1': 5},
      );
      await expectLater(
        target.service.restoreFromJson(json, mode: BackupRestoreMode.replace),
        throwsStateError,
      );
      expect(target.coordinator.isRecoveryBlocked, isTrue);
      expect(target.storage.getNullable<String>(HiveBox.localeKey), 'en');
      await expectLater(
        target.storage.setValue(HiveBox.localeKey, 'es'),
        throwsStateError,
      );
      expect(await target.service.recoverPendingRestore(), isTrue);
      expect(target.coordinator.isRecoveryBlocked, isFalse);
      expect(target.storage.getNullable<String>(HiveBox.localeKey), 'en');
      await target.storage.setValue(HiveBox.localeKey, 'es');
      expect(target.storage.getNullable<String>(HiveBox.localeKey), 'es');
    },
  );

  test(
    'launcher icon update failure rolls back device and Hive state',
    () async {
      await target.storage.setValue(HiveBox.localeKey, 'en');
      final service = BackupService(
        storage: target.storage,
        playlistDb: target.db,
        coordinator: target.coordinator,
        readLauncherIcon: () async => target.icon,
        writeLauncherIcon: (icon) async {
          target.icon = icon;
          // Simulate an Android component write that changes the active alias
          // before reporting failure.
          return icon != AppIconVariant.midnight;
        },
      );
      final json = _backup(
        icon: AppIconVariant.midnight,
        settings: {HiveBox.localeKey: 'ru'},
      );
      await expectLater(service.restoreFromJson(json), throwsStateError);
      expect(target.icon, AppIconVariant.defaultIcon);
      expect(target.storage.getNullable<String>(HiveBox.localeKey), 'en');
      expect(
        target.storage.getNullable<Object>(HiveBox.pendingRestoreJournalKey),
        isNull,
      );
    },
  );

  test('rollback restores exact playlist snapshots, offline members, artwork, and lyrics', () async {
    final oldCover = (await PlaylistCoverStorage.importCoverBytes(_cover))!;
    final old = await target.db.createPlaylistWithMetadata(
      'Original',
      description: 'Original description',
      coverPath: oldCover,
      isPinned: true,
      pinOrder: 2,
    );
    await target.db.addToPlaylist(old, _song(999));
    await target.db.createSmartPlaylist(
      'Smart',
      _smart,
      isPinned: true,
      pinOrder: 1,
    );
    final before = await target.db.exportRawSnapshotUnlocked();
    await target.storage.setValue(LyricsResolver.userOverrideKey(8), 'Keep');
    await target.storage.setValue(HiveBox.lifetimeListeningSecondsKey, 70);
    target.library = [_song(42)];
    target.db.failOn = 'Broken';
    final json = _backup(
      tracks: {'1': _recording},
      playlists: [
        BackupPlaylist(name: 'First', trackRefs: ['1'], coverBytes: _cover),
        const BackupPlaylist(name: 'Broken', trackRefs: []),
      ],
      lyrics: const {'1': BackupLyrics(text: 'Replace')},
    );
    await expectLater(
      target.service.restoreFromJson(json, mode: BackupRestoreMode.replace),
      throwsStateError,
    );
    expect(await target.db.exportRawSnapshotUnlocked(), before);
    expect(target.db.getStoredSongIds(old), [999]);
    expect(
      await File(oldCover).parent.list().map((entry) => entry.path).toList(),
      [oldCover],
    );
    expect(
      target.storage.getNullable<int>(HiveBox.lifetimeListeningSecondsKey),
      70,
    );
    expect(
      target.storage.getNullable<String>(LyricsResolver.userOverrideKey(8)),
      'Keep',
    );
    expect(
      target.storage.getNullable<String>(LyricsResolver.userOverrideKey(42)),
      isNull,
    );
    expect(
      target.storage.getNullable<Object>(HiveBox.pendingRestoreJournalKey),
      isNull,
    );
  });

  test(
    'startup reopens Hive and rolls back an interrupted restore exactly once',
    () async {
      final old = await target.db.createPlaylistWithMetadata(
        'Original',
        description: 'Keep this',
      );
      await target.db.addToPlaylist(old, _song(777));
      final before = await target.db.exportRawSnapshotUnlocked();
      await target.storage.setValue(HiveBox.favoriteSongsKey, ['7', '8']);
      await target.storage.setValue(HiveBox.playCountsKey, {'7': 12});
      await target.storage.setValue(
        LyricsResolver.userOverrideKey(7),
        'Old lyrics',
      );
      final transaction = BackupRestoreTransaction(target.storage, target.db);
      final cover = await target.coordinator.runExclusive(() async {
        await transaction.begin([
          HiveBox.favoriteSongsKey,
          HiveBox.playCountsKey,
          LyricsResolver.userOverrideKey(7),
        ], launcherIcon: AppIconVariant.sunset);
        await target.storage.deleteValue(HiveBox.favoriteSongsKey);
        await target.storage.deleteValue(HiveBox.playCountsKey);
        await target.storage.setValue(
          LyricsResolver.userOverrideKey(7),
          'Interrupted lyrics',
        );
        await target.db.deletePlaylistUnlocked(old, deleteCover: false);
        final newCover = (await PlaylistCoverStorage.importCoverBytes(
          _cover,
          beforeWrite: transaction.trackCover,
        ))!;
        await target.db.createPlaylistWithMetadataUnlocked(
          'Partial',
          coverPath: newCover,
        );
        return newCover;
      });
      await Hive.close();
      target = await _Device.open('target');
      expect(await target.service.recoverPendingRestore(), isTrue);
      expect(await target.db.exportRawSnapshotUnlocked(), before);
      expect(target.storage.getNullable<Object>(HiveBox.favoriteSongsKey), [
        '7',
        '8',
      ]);
      expect(target.storage.getNullable<Object>(HiveBox.playCountsKey), {
        '7': 12,
      });
      expect(
        target.storage.getNullable<String>(LyricsResolver.userOverrideKey(7)),
        'Old lyrics',
      );
      expect(target.icon, AppIconVariant.sunset);
      expect(await File(cover).exists(), isFalse);
      expect(await target.service.recoverPendingRestore(), isFalse);
      expect(await target.db.exportRawSnapshotUnlocked(), before);
    },
  );

  test('frozen 2.4.6 v3 backup fixture remains restorable', () async {
    final raw = await File('test/fixtures/backup_v3_2_4_6.json').readAsString();
    final payload = BackupService.decodeBackup(raw);
    expect(payload.tracks['1']?.title, 'Fixture Track');
    expect(payload.tracks['2'], isNull);
    target.library = [
      SongModel({
        '_id': 42,
        'title': 'Fixture Track',
        'artist': 'Fixture Artist',
        '_data': '/storage/Music/fixture.mp3',
        'duration': 180000,
      }),
    ];
    final summary = await target.service.restoreFromJson(
      raw,
      mode: BackupRestoreMode.replace,
    );
    expect(summary.favoritesCount, 1);
    expect(summary.playlistsCount, 1);
    expect(target.storage.getNullable<String>(HiveBox.localeKey), 'en');
    final playlists = await target.db.getPlaylists();
    expect(playlists.single.playlist, 'Fixture Playlist');
    expect(target.db.getStoredSongIds(playlists.single.id), [42]);
  });

  test(
    'concurrent preferences, playback and another restore wait for rollback',
    () async {
      target.library = [_song(42)];
      await target.storage.setValue(HiveBox.localeKey, 'en');
      target.db.failOn = 'Blocked';
      final started = Completer<void>();
      final release = Completer<void>();
      target.db.onFail = () {
        started.complete();
        return release.future;
      };
      final first = expectLater(
        target.service.restoreFromJson(
          _backup(
            settings: {HiveBox.localeKey: 'ru'},
            playlists: const [BackupPlaylist(name: 'Blocked', trackRefs: [])],
          ),
          mode: BackupRestoreMode.replace,
        ),
        throwsStateError,
      );
      await started.future;
      final preference = target.storage.setValue(HiveBox.localeKey, 'es');
      final repo = SongRepository(
        storage: target.storage,
        audioQuery: MediaLibrary(),
        playlistDb: target.db,
        coordinator: target.coordinator,
      );
      final playback = repo.incrementPlayCount('42');
      final second = target.service.restoreFromJson(
        _backup(tracks: {'1': _recording}, favorites: ['1'], counts: {'1': 5}),
      );
      expect(target.storage.getNullable<String>(HiveBox.localeKey), 'ru');
      release.complete();
      await Future.wait([first, preference, playback, second]);
      expect(target.storage.getNullable<String>(HiveBox.localeKey), 'es');
      expect(target.storage.getNullable<Object>(HiveBox.favoriteSongsKey), [
        '42',
      ]);
      expect(repo.getPlayCount('42'), 5);
    },
  );
}

class _Device {
  _Device(this.storage, this.db, this.coordinator);

  final _TrackingStorage storage;
  final _FaultInjectingPlaylistDB db;
  final StorageMutationCoordinator coordinator;
  List<SongModel> library = [];
  AppIconVariant icon = AppIconVariant.defaultIcon;

  static Future<_Device> open(String name) async {
    final coordinator = StorageMutationCoordinator();
    final storage = _TrackingStorage(
      await Hive.openBox<dynamic>('${name}_settings'),
    );
    storage.attachCoordinator(coordinator);
    return _Device(
      storage,
      _FaultInjectingPlaylistDB(
        playlistsBox: await Hive.openBox<dynamic>('${name}_playlists'),
        playlistSongsBox: await Hive.openBox<dynamic>('${name}_tracks'),
        coordinator: coordinator,
      ),
      coordinator,
    );
  }

  BackupService get service => BackupService(
    storage: storage,
    playlistDb: db,
    coordinator: coordinator,
    loadLibrarySongs: () async => library,
    readLauncherIcon: () async => icon,
    writeLauncherIcon: (variant) async {
      icon = variant;
      return true;
    },
  );
}

class _TrackingStorage extends HiveAppStorage {
  _TrackingStorage(super.box);
  int writes = 0;
  String? failKey;
  String? failDeleteKey;

  @override
  Future<void> setValue(String key, dynamic value) async {
    writes++;
    if (key == failKey) {
      failKey = null;
      throw StateError('Injected write failure');
    }
    await super.setValue(key, value);
  }

  @override
  Future<void> deleteValue(String key) async {
    if (key == failDeleteKey) {
      failDeleteKey = null;
      throw StateError('Injected delete failure');
    }
    await super.deleteValue(key);
  }
}

class _FaultInjectingPlaylistDB extends PlaylistDB {
  _FaultInjectingPlaylistDB({
    required super.playlistsBox,
    required super.playlistSongsBox,
    required super.coordinator,
  }) : super.forTesting();

  String? failOn;
  Future<void> Function()? onFail;

  @override
  Future<int> createPlaylistWithMetadataUnlocked(
    String name, {
    String description = '',
    String? coverPath,
    bool isPinned = false,
    int pinOrder = 0,
  }) async {
    if (name == failOn) {
      await onFail?.call();
      throw StateError('Injected playlist failure');
    }
    return super.createPlaylistWithMetadataUnlocked(
      name,
      description: description,
      coverPath: coverPath,
      isPinned: isPinned,
      pinOrder: pinOrder,
    );
  }
}
