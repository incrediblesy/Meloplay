import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/backup_service.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
import 'package:meloplay/src/core/services/playlist_db.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/core/media/media_library.dart';

import '../../../helpers/fake_storage.dart';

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
  Future<List<SongModel>> getPlaylistSongs(int playlistId) async {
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
  Future<bool> addToPlaylist(int playlistId, SongModel song) async {
    _songs.putIfAbsent(playlistId, () => []).add(song);
    return true;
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

    test('decodeBackup handles null playCount values without throwing', () {
      final decoded = BackupService.decodeBackup(
        '{"version":1,"playCounts":{"1":3,"2":null}}',
      );
      expect(decoded.playCounts, {'1': 3, '2': 0});
    });

    test(
      'exportToJson and restoreFromJson roundtrip Material You, locale, equalizer, and deduplicate playlists',
      () async {
        final sourceStorage = FakeAppStorage();
        final sourceDb = _InMemoryPlaylistDB();
        await sourceStorage.setValue(HiveBox.favoriteSongsKey, ['1', '2']);
        await sourceStorage.setValue(HiveBox.playCountsKey, {'1': 7});
        await sourceStorage.setValue(HiveBox.dynamicColorKey, true);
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
          targetStorage.getValue<bool>(HiveBox.dynamicColorKey, defaultValue: false),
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
      },
    );
  });
}
