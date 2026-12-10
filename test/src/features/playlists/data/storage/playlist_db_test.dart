import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';

class _FakeBox implements Box<dynamic> {
  final Map<dynamic, dynamic> _store = {};

  @override
  dynamic get(dynamic key, {dynamic defaultValue}) {
    return _store.containsKey(key) ? _store[key] : defaultValue;
  }

  @override
  Future<void> put(dynamic key, dynamic value) async {
    _store[key] = value;
  }

  @override
  Future<void> delete(dynamic key) async {
    _store.remove(key);
  }

  @override
  Iterable<dynamic> get keys => _store.keys;

  @override
  Iterable<dynamic> get values => _store.values;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('PlaylistDB', () {
    late _FakeBox playlistsBox;
    late _FakeBox songsBox;
    late List<SongModel> librarySongs;
    late PlaylistDB db;

    setUp(() async {
      playlistsBox = _FakeBox();
      songsBox = _FakeBox();
      await playlistsBox.put(HiveBox.counterKey, 0);
      librarySongs = [
        SongModel({'_id': 1, 'title': 'One', '_data': '/1.mp3'}),
        SongModel({'_id': 2, 'title': 'Two', '_data': '/2.mp3'}),
        SongModel({'_id': 3, 'title': 'Three', '_data': '/3.mp3'}),
      ];
      db = PlaylistDB.forTesting(
        playlistsBox: playlistsBox,
        playlistSongsBox: songsBox,
        querySongs: () async => librarySongs,
      );
    });

    test('getPlaylistSongs preserves saved insertion order rather than library order', () async {
      final id = await db.createPlaylist('Ordered Mix');
      await db.addToPlaylist(id, librarySongs[2]); // 3
      await db.addToPlaylist(id, librarySongs[0]); // 1
      await db.addToPlaylist(id, librarySongs[1]); // 2

      final songs = await db.getPlaylistSongs(id);
      expect(songs.map((s) => s.id).toList(), [3, 1, 2]);
    });

    test('create, update count, remove song, and delete playlist', () async {
      final id = await db.createPlaylist('Favorites');
      await db.addMultipleToPlaylist(id, [librarySongs[0], librarySongs[1]]);
      expect(await db.getPlaylistSongCount(id), 2);
      expect(await db.isSongInPlaylist(id, 1), isTrue);

      await db.removeFromPlaylist(id, 1);
      expect(await db.getPlaylistSongCount(id), 1);
      expect(await db.isSongInPlaylist(id, 1), isFalse);

      final details = await db.getPlaylistDetails(id);
      expect(details?['name'], 'Favorites');

      await db.deletePlaylist(id);
      expect(await db.getPlaylists(), isEmpty);
    });

    test(
      'getPlaylistSongs never prunes temporarily unavailable tracks on read',
      () async {
        final id = await db.createPlaylist('SD Card Mix');
        await db.addMultipleToPlaylist(id, [
          librarySongs[2], // 3
          librarySongs[0], // 1
          librarySongs[1], // 2
        ]);

        // Simulate SD card unmounted / partial MediaStore result (only track 1 visible).
        final fullLibrary = List<SongModel>.from(librarySongs);
        librarySongs = [fullLibrary[0]];

        final partial = await db.getPlaylistAvailability(id);
        expect(partial.songs.map((s) => s.id).toList(), [1]);
        expect(partial.missingCount, 2);
        expect(partial.allIds, [3, 1, 2]);
        expect(db.getStoredSongIds(id), [3, 1, 2]);

        // Simulate empty library / transient permission loss.
        librarySongs = [];
        expect(await db.getPlaylistSongs(id), isEmpty);
        expect(db.getStoredSongIds(id), [3, 1, 2]);

        // Reconnecting storage restores full visibility and exact saved order.
        librarySongs = fullLibrary;
        final restored = await db.getPlaylistSongs(id);
        expect(restored.map((s) => s.id).toList(), [3, 1, 2]);
      },
    );
  });
}
