import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/storage/backup_service.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

import '../../../helpers/fake_storage.dart';

class _FailingStorage extends FakeAppStorage {
  _FailingStorage({required this.failOnKey});

  final String failOnKey;

  @override
  Future<void> setValue(String key, dynamic value) async {
    if (key == failOnKey) {
      throw StateError('Simulated write failure on $key');
    }
    await super.setValue(key, value);
  }
}

class _InMemoryPlaylistDB implements PlaylistDB {
  int _nextId = 1;
  final Map<int, String> _names = {};
  final Map<int, List<SongModel>> _songs = {};

  @override
  Future<void> init() async {}

  @override
  Future<List<Playlist>> getPlaylists() async {
    return _names.entries
        .map(
          (e) => Playlist(
            id: e.key,
            playlist: e.value,
            numOfSongs: _songs[e.key]?.length ?? 0,
          ),
        )
        .toList();
  }

  @override
  Future<List<SongModel>> getPlaylistSongs(
    int playlistId, {
    bool rethrowErrors = false,
  }) async {
    return List.of(_songs[playlistId] ?? const []);
  }

  @override
  Future<int> createPlaylist(String name) async {
    final id = _nextId++;
    _names[id] = name;
    _songs[id] = [];
    return id;
  }

  @override
  Future<int> createPlaylistWithMetadata(
    String name, {
    String description = '',
    String? coverPath,
    bool isPinned = false,
    int pinOrder = 0,
  }) => createPlaylist(name);

  @override
  Future<bool> addToPlaylist(int playlistId, SongModel song) async {
    _songs.putIfAbsent(playlistId, () => []).add(song);
    return true;
  }

  @override
  Future<void> deletePlaylist(int id) async {
    _names.remove(id);
    _songs.remove(id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('BackupService serialization', () {
    test('encodeBackup and decodeBackup roundtrip all fields', () {
      const payload = BackupPayload(
        version: 1,
        exportedAt: '2026-11-30T12:00:00.000Z',
        favoriteIds: ['10', '20', '30'],
        playCounts: {'10': 5, '20': 12},
        settings: {'theme': 'Emerald', 'amoledBlack': true},
        playlists: [
          BackupPlaylist(
            name: 'Chill',
            songs: [
              {'_id': 10, 'title': 'Track A'},
            ],
          ),
        ],
      );

      final encoded = BackupService.encodeBackup(payload);
      final decoded = BackupService.decodeBackup(encoded);

      expect(decoded.version, 1);
      expect(decoded.exportedAt, '2026-11-30T12:00:00.000Z');
      expect(decoded.favoriteIds, ['10', '20', '30']);
      expect(decoded.playCounts, {'10': 5, '20': 12});
      expect(decoded.settings['theme'], 'Emerald');
      expect(decoded.settings['amoledBlack'], true);
      expect(decoded.playlists, hasLength(1));
      expect(decoded.playlists.first.name, 'Chill');
      expect(decoded.playlists.first.songs.first['title'], 'Track A');
    });

    test('decodeBackup throws FormatException on non-map JSON', () {
      expect(
        () => BackupService.decodeBackup('[1, 2, 3]'),
        throwsA(isA<FormatException>()),
      );
    });

    test('decodeBackup throws FormatException on unsupported version', () {
      expect(
        () => BackupService.decodeBackup('{"version":999}'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => BackupService.decodeBackup('{"version":0}'),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => BackupService.decodeBackup('{"version":"1"}'),
        throwsA(isA<FormatException>()),
      );
    });

    test('decodeBackup handles null playCount values without throwing', () {
      final decoded = BackupService.decodeBackup(
        '{"version":1,"playCounts":{"1":3,"2":null}}',
      );
      expect(decoded.playCounts, {'1': 3, '2': 0});
    });

    test('exportToJson and restoreFromJson roundtrip Material You, locale, equalizer, and deduplicate playlists', () async {
      final sourceStorage = FakeAppStorage();
      final sourceDb = _InMemoryPlaylistDB();
      await sourceStorage.setValue(HiveBox.favoriteSongsKey, ['1', '2']);
      await sourceStorage.setValue(HiveBox.playCountsKey, {'1': 7});
      await sourceStorage.setValue(HiveBox.dynamicColorKey, true);
      await sourceStorage.setValue(HiveBox.artworkColorKey, true);
      await sourceStorage.setValue(HiveBox.localeKey, 'ru');
      await sourceStorage.setValue(HiveBox.equalizerEnabledKey, true);
      await sourceStorage.setValue(HiveBox.equalizerPresetKey, 'Rock');
      await sourceStorage.setValue(HiveBox.equalizerBandsKey, [
        1.0,
        0.5,
        0.0,
        0.5,
        1.0,
      ]);

      final pid = await sourceDb.createPlaylist('Workout');
      await sourceDb.addToPlaylist(
        pid,
        SongModel({'_id': 1, 'title': 'Pump It', '_data': '/a.mp3'}),
      );

      final exporter = BackupService(
        storage: sourceStorage,
        playlistDb: sourceDb,
      );
      final json = await exporter.exportToJson();

      final targetStorage = FakeAppStorage();
      final targetDb = _InMemoryPlaylistDB();
      final restorer = BackupService(
        storage: targetStorage,
        playlistDb: targetDb,
      );
      final summary = await restorer.restoreFromJson(json);

      expect(summary.favoritesCount, 2);
      expect(summary.playlistsCount, 1);
      expect(summary.playCountsCount, 1);
      expect(
        targetStorage.getValue<bool>(
          HiveBox.dynamicColorKey,
          defaultValue: false,
        ),
        true,
      );
      expect(
        targetStorage.getValue<bool>(
          HiveBox.artworkColorKey,
          defaultValue: false,
        ),
        true,
      );
      expect(targetStorage.getNullable<String>(HiveBox.localeKey), 'ru');
      expect(
        targetStorage.getValue<bool>(
          HiveBox.equalizerEnabledKey,
          defaultValue: false,
        ),
        true,
      );
      expect(
        targetStorage.getValue<String>(
          HiveBox.equalizerPresetKey,
          defaultValue: '',
        ),
        'Rock',
      );

      // Restoring the same backup again must not duplicate existing playlists
      final secondSummary = await restorer.restoreFromJson(json);
      expect(secondSummary.playlistsCount, 0);
      expect(await targetDb.getPlaylists(), hasLength(1));
    });

    test('restoreFromJson rolls back storage writes when an intermediate write fails', () async {
      final storage = _FailingStorage(failOnKey: HiveBox.playCountsKey);
      // Seed initial state that should be preserved on rollback
      await storage.setValue(HiveBox.favoriteSongsKey, ['existing']);
      final db = _InMemoryPlaylistDB();

      const payload = BackupPayload(
        version: 1,
        exportedAt: '2026-12-05T00:00:00.000Z',
        favoriteIds: ['new1', 'new2'],
        playCounts: {'new1': 3},
        settings: {'theme': 'Ocean'},
        playlists: [BackupPlaylist(name: 'ShouldNotPersist', songs: [])],
      );

      final service = BackupService(storage: storage, playlistDb: db);
      await expectLater(
        () => service.restoreFromJson(BackupService.encodeBackup(payload)),
        throwsA(isA<StateError>()),
      );

      expect(
        storage.getValue<List<dynamic>>(
          HiveBox.favoriteSongsKey,
          defaultValue: const [],
        ),
        ['existing'],
      );
      expect(storage.getNullable<String>(HiveBox.themeKey), isNull);
      expect(await db.getPlaylists(), isEmpty);
    });

    test('exportToJson and restoreFromJson remap song IDs across devices via metadata', () async {
      final deviceASongs = [
        SongModel({
          '_id': 101,
          'title': 'Midnight City',
          'artist': 'M83',
          '_data': '/storage/deviceA/midnight.mp3',
        }),
        SongModel({
          '_id': 102,
          'title': 'Intro',
          'artist': 'The xx',
          '_data': '/storage/deviceA/intro.flac',
        }),
      ];

      final sourceStorage = FakeAppStorage();
      final sourceDb = _InMemoryPlaylistDB();
      await sourceStorage.setValue(HiveBox.favoriteSongsKey, ['101']);
      await sourceStorage.setValue(HiveBox.playCountsKey, {'101': 9, '102': 4});
      final pid = await sourceDb.createPlaylist('Roadtrip');
      await sourceDb.addToPlaylist(pid, deviceASongs[0]);

      final exporter = BackupService(
        storage: sourceStorage,
        playlistDb: sourceDb,
        loadLibrarySongs: () async => deviceASongs,
      );
      final json = await exporter.exportToJson();

      final deviceBSongs = [
        SongModel({
          '_id': 5001,
          'title': 'Midnight City',
          'artist': 'M83',
          '_data': '/sdcard/Music/midnight.mp3',
        }),
        SongModel({
          '_id': 5002,
          'title': 'Intro',
          'artist': 'The xx',
          '_data': '/sdcard/Other/renamed_intro.flac',
        }),
      ];

      final targetStorage = FakeAppStorage();
      final targetDb = _InMemoryPlaylistDB();
      final restorer = BackupService(
        storage: targetStorage,
        playlistDb: targetDb,
        loadLibrarySongs: () async => deviceBSongs,
      );
      final summary = await restorer.restoreFromJson(json);

      expect(summary.favoritesCount, 1);
      expect(summary.playCountsCount, 2);
      expect(summary.playlistsCount, 1);
      expect(
        targetStorage.getValue<List<dynamic>>(
          HiveBox.favoriteSongsKey,
          defaultValue: const [],
        ),
        ['5001'],
      );
      expect(
        targetStorage.getValue<Map<dynamic, dynamic>>(
          HiveBox.playCountsKey,
          defaultValue: const {},
        ),
        {'5001': 9, '5002': 4},
      );
      final restoredPlaylists = await targetDb.getPlaylists();
      final restoredSongs = await targetDb.getPlaylistSongs(
        restoredPlaylists.first.id,
      );
      expect(restoredSongs.single.id, 5001);
    });

    test(
      'cross-device restore remaps correctly even on MediaStore ID collisions',
      () async {
        final deviceASongs = [
          SongModel({
            '_id': 10,
            'title': 'Midnight City',
            'artist': 'M83',
            '_data': '/storage/deviceA/midnight.mp3',
          }),
        ];

        final sourceStorage = FakeAppStorage();
        final sourceDb = _InMemoryPlaylistDB();
        await sourceStorage.setValue(HiveBox.favoriteSongsKey, ['10']);
        await sourceStorage.setValue(HiveBox.playCountsKey, {'10': 7});
        final pid = await sourceDb.createPlaylist('Favorites Mix');
        await sourceDb.addToPlaylist(pid, deviceASongs.first);

        final exporter = BackupService(
          storage: sourceStorage,
          playlistDb: sourceDb,
          loadLibrarySongs: () async => deviceASongs,
        );
        final json = await exporter.exportToJson();

        // Device B has a DIFFERENT song at _id 10, while Midnight City is at _id 99.
        final deviceBSongs = [
          SongModel({
            '_id': 10,
            'title': 'Completely Different Song',
            'artist': 'Other Artist',
            '_data': '/sdcard/Music/other.mp3',
          }),
          SongModel({
            '_id': 99,
            'title': 'Midnight City',
            'artist': 'M83',
            '_data': '/sdcard/Music/midnight.mp3',
          }),
        ];

        final targetStorage = FakeAppStorage();
        final targetDb = _InMemoryPlaylistDB();
        final restorer = BackupService(
          storage: targetStorage,
          playlistDb: targetDb,
          loadLibrarySongs: () async => deviceBSongs,
        );
        await restorer.restoreFromJson(json);

        expect(
          targetStorage.getValue<List<dynamic>>(
            HiveBox.favoriteSongsKey,
            defaultValue: const [],
          ),
          ['99'],
        );
        expect(
          targetStorage.getValue<Map<dynamic, dynamic>>(
            HiveBox.playCountsKey,
            defaultValue: const {},
          ),
          {'99': 7},
        );
        final restoredPlaylists = await targetDb.getPlaylists();
        final restoredSongs = await targetDb.getPlaylistSongs(
          restoredPlaylists.first.id,
        );
        expect(restoredSongs.single.id, 99);
      },
    );

    test(
      'BackupService.allowedSettingsKeys matches HiveBox.backupPreferenceKeys',
      () {
        expect(BackupService.allowedSettingsKeys, HiveBox.backupPreferenceKeys);
      },
    );

    test('sanitizeSettings drops invalid types and out-of-range values', () {
      final clean = BackupService.sanitizeSettings({
        HiveBox.amoledBlackKey: 'not-a-bool',
        HiveBox.minSongDurationKey: -50,
        HiveBox.equalizerBandsKey: [0.0, 999.0],
        HiveBox.themeKey: 'Emerald',
        HiveBox.equalizerEnabledKey: true,
        'unknownKey': 'malicious',
      });
      expect(clean, {
        HiveBox.themeKey: 'Emerald',
        HiveBox.equalizerEnabledKey: true,
      });
    });

    test('merge mode preserves existing favorites and play counts; colliding IDs stay unmatched', () async {
      final storage = FakeAppStorage();
      final db = _InMemoryPlaylistDB();
      await storage.setValue(HiveBox.favoriteSongsKey, ['500']);
      await storage.setValue(HiveBox.playCountsKey, {'500': 10, '1': 4});

      // On this device, ID 1 belongs to a DIFFERENT song than the backup's ID 1.
      final deviceSongs = [
        SongModel({
          '_id': 1,
          'title': 'Completely Different Song',
          'artist': 'Other Artist',
          '_data': '/music/different.mp3',
        }),
        SongModel({
          '_id': 500,
          'title': 'Existing Favorite',
          'artist': 'Artist A',
          '_data': '/music/existing.mp3',
        }),
      ];

      final rawJson = BackupService.encodeBackup(
        const BackupPayload(
          version: 1,
          exportedAt: '2026-12-09T00:00:00Z',
          favoriteIds: ['1'],
          playCounts: {'1': 9},
          settings: {},
          playlists: [],
          trackMetadata: {
            '1': {
              'fileName': 'old_track.mp3',
              'title': 'Old Track',
              'artist': 'Old Artist',
            },
          },
        ),
      );

      final service = BackupService(
        storage: storage,
        playlistDb: db,
        loadLibrarySongs: () async => deviceSongs,
      );

      final preview = await service.previewFromJson(rawJson);
      expect(preview.matchedFavoritesCount, 0);
      expect(preview.unmatchedFavoritesCount, 1);

      final summary = await service.restoreFromJson(rawJson);
      expect(summary.favoritesCount, 0);
      expect(summary.unmatchedCount, 2); // 1 fav + 1 playCount colliding ID
      // Existing favorites and play counts untouched.
      expect(
        storage.getValue<List<dynamic>>(
          HiveBox.favoriteSongsKey,
          defaultValue: const [],
        ),
        ['500'],
      );
      expect(
        storage.getValue<Map<dynamic, dynamic>>(
          HiveBox.playCountsKey,
          defaultValue: const {},
        ),
        {'500': 10, '1': 4},
      );
    });

    test('replace mode replaces playlists, favorites, and play counts even when empty', () async {
      final storage = FakeAppStorage();
      final db = _InMemoryPlaylistDB();
      await storage.setValue(HiveBox.favoriteSongsKey, ['10', '20']);
      await storage.setValue(HiveBox.playCountsKey, {'10': 8});
      final oldId = await db.createPlaylist('Chill');
      await db.addToPlaylist(oldId, SongModel({'_id': 10, 'title': 'Old'}));
      await db.createPlaylist('ToBeRemoved');

      final rawJson = BackupService.encodeBackup(
        const BackupPayload(
          version: 1,
          exportedAt: '2026-12-09T00:00:00Z',
          favoriteIds: [],
          playCounts: {},
          settings: {},
          playlists: [
            BackupPlaylist(
              name: 'Chill',
              songs: [
                {'_id': 99, 'title': 'New Track', '_data': '/new.mp3'},
              ],
            ),
          ],
        ),
      );

      final service = BackupService(
        storage: storage,
        playlistDb: db,
        loadLibrarySongs: () async => [
          SongModel({'_id': 99, 'title': 'New Track', '_data': '/new.mp3'}),
        ],
      );

      final preview = await service.previewFromJson(
        rawJson,
        mode: BackupRestoreMode.replace,
      );
      expect(preview.playlistsToImport, 1);
      expect(preview.skippedPlaylistsCount, 0);

      final summary = await service.restoreFromJson(
        rawJson,
        mode: BackupRestoreMode.replace,
      );
      expect(summary.playlistsCount, 1);
      expect(summary.favoritesCount, 0);
      expect(
        storage.getValue<List<dynamic>>(
          HiveBox.favoriteSongsKey,
          defaultValue: const ['nonempty'],
        ),
        isEmpty,
      );
      expect(
        storage.getValue<Map<dynamic, dynamic>>(
          HiveBox.playCountsKey,
          defaultValue: const {'nonempty': 1},
        ),
        isEmpty,
      );
      final playlists = await db.getPlaylists();
      expect(playlists.map((p) => p.playlist).toList(), ['Chill']);
      final chillSongs = await db.getPlaylistSongs(playlists.single.id);
      expect(chillSongs.single.id, 99);
      expect(
        storage.getNullable<dynamic>(HiveBox.pendingRestoreJournalKey),
        isNull,
      );
    });

    test('recoverPendingRestore rolls back interrupted restore journal idempotently', () async {
      final storage = FakeAppStorage();
      final db = _InMemoryPlaylistDB();

      // Simulate post-crash dirty state left behind mid-Replace restore:
      // favorites/play counts wiped, old playlist deleted, partial playlist added.
      await storage.setValue(HiveBox.favoriteSongsKey, <String>[]);
      await storage.setValue(HiveBox.playCountsKey, <String, int>{});
      final partialId = await db.createPlaylist('Partial Imported');
      await db.addToPlaylist(
        partialId,
        SongModel({'_id': 99, 'title': 'Partial'}),
      );

      // Durable pre-restore journal written before mutations began:
      await storage.setValue(HiveBox.pendingRestoreJournalKey, {
        'version': 1,
        'storage': {
          HiveBox.favoriteSongsKey: ['7', '8'],
          HiveBox.playCountsKey: {'7': 12},
        },
        'playlists': [
          {
            'name': 'Original Mix',
            'songs': [
              {'_id': 7, 'title': 'Original Track', '_data': '/orig.mp3'},
            ],
          },
        ],
      });

      final service = BackupService(
        storage: storage,
        playlistDb: db,
        loadLibrarySongs: () async => const [],
      );

      // First startup recovery must restore pre-crash state and clear journal.
      expect(await service.recoverPendingRestore(), isTrue);
      expect(
        storage.getValue<List<dynamic>>(
          HiveBox.favoriteSongsKey,
          defaultValue: const [],
        ),
        ['7', '8'],
      );
      expect(
        storage.getValue<Map<dynamic, dynamic>>(
          HiveBox.playCountsKey,
          defaultValue: const {},
        ),
        {'7': 12},
      );
      final playlists = await db.getPlaylists();
      expect(playlists.map((p) => p.playlist).toList(), ['Original Mix']);
      final restoredSongs = await db.getPlaylistSongs(playlists.single.id);
      expect(restoredSongs.single.id, 7);
      expect(
        storage.getNullable<dynamic>(HiveBox.pendingRestoreJournalKey),
        isNull,
      );

      // Second call is idempotent no-op.
      expect(await service.recoverPendingRestore(), isFalse);
    });

    test('shared StorageMutationCoordinator serializes concurrent BackupService instances and SongRepository writes', () async {
      final storage = FakeAppStorage();
      final db = _InMemoryPlaylistDB();
      final coordinator = StorageMutationCoordinator();
      final repo = SongRepository(
        storage: storage,
        audioQuery: MediaLibrary(),
        playlistDb: db,
        coordinator: coordinator,
      );
      final serviceA = BackupService(
        storage: storage,
        playlistDb: db,
        coordinator: coordinator,
        loadLibrarySongs: () async => const [],
      );
      final serviceB = BackupService(
        storage: storage,
        playlistDb: db,
        coordinator: coordinator,
        loadLibrarySongs: () async => const [],
      );

      final backupJsonA = BackupService.encodeBackup(
        const BackupPayload(
          version: 1,
          exportedAt: '2026-12-09T12:00:00.000Z',
          favoriteIds: ['1'],
          playCounts: {'1': 5},
          settings: {},
          playlists: [],
        ),
      );
      final backupJsonB = BackupService.encodeBackup(
        const BackupPayload(
          version: 1,
          exportedAt: '2026-12-09T12:01:00.000Z',
          favoriteIds: ['2'],
          playCounts: {'2': 3},
          settings: {},
          playlists: [],
        ),
      );

      await Future.wait([
        serviceA.restoreFromJson(backupJsonA, mode: BackupRestoreMode.replace),
        repo.incrementPlayCount('1'),
        serviceB.restoreFromJson(backupJsonB, mode: BackupRestoreMode.merge),
      ]);

      expect(
        storage.getValue<List<dynamic>>(
          HiveBox.favoriteSongsKey,
          defaultValue: const [],
        ),
        containsAll(['1', '2']),
      );
      final counts = storage.getValue<Map<dynamic, dynamic>>(
        HiveBox.playCountsKey,
        defaultValue: const {},
      );
      expect(counts['1'], anyOf(5, 6));
      expect(counts['2'], 3);
    });
  });
}
