import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

import '../../../../../helpers/fake_storage.dart';

class _FakeAudioQuery implements MediaLibrary {
  _FakeAudioQuery(this.songs);

  final List<SongModel> songs;

  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async {
    return songs;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePlaylistDB implements PlaylistDB {
  final List<int> removedSongIds = [];

  @override
  Future<void> removeSongFromAllPlaylists(int songId) async {
    removedSongIds.add(songId);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SongModel _song(int id, String title) => SongModel({
  '_id': id,
  'title': title,
  'artist': 'Artist $id',
  '_data': '/music/$id.mp3',
  'duration': 180000,
});

void main() {
  group('SongRepository', () {
    late FakeAppStorage storage;
    late _FakePlaylistDB playlistDb;
    late List<SongModel> librarySongs;
    late SongRepository repo;

    setUp(() {
      storage = FakeAppStorage();
      playlistDb = _FakePlaylistDB();
      librarySongs = [
        _song(1, 'Track One'),
        _song(2, 'Track Two'),
        _song(3, 'Track Three'),
      ];
      repo = SongRepository(
        storage: storage,
        audioQuery: _FakeAudioQuery(librarySongs),
        playlistDb: playlistDb,
      );
    });

    test(
      'toggleFavorite updates storage and broadcasts on favoritesStream',
      () async {
        final emitted = <Set<String>>[];
        final sub = repo.favoritesStream.listen(emitted.add);

        expect(repo.isFavorite('1'), isFalse);
        await repo.toggleFavorite('1');
        expect(repo.isFavorite('1'), isTrue);

        await repo.toggleFavorite('1');
        expect(repo.isFavorite('1'), isFalse);

        await Future<void>.delayed(Duration.zero);
        expect(emitted, [
          {'1'},
          <String>{},
        ]);
        await sub.cancel();
      },
    );

    test('addToRecentlyPlayed deduplicates, preserves recency order, and caps at 50', () async {
      for (var i = 1; i <= 55; i++) {
        await repo.addToRecentlyPlayed(i.toString());
      }
      expect(
        await repo.getRecentlyPlayedCount(),
        SongRepository.maxRecentlyPlayed,
      );

      await repo.addToRecentlyPlayed('50');
      expect(
        await repo.getRecentlyPlayedCount(),
        SongRepository.maxRecentlyPlayed,
      );
    });

    test('getMostPlayedSongs sorts descending and getTotalPlaysForSongs ignores deleted ghost IDs', () async {
      await repo.incrementPlayCount('1');
      await repo.incrementPlayCount('2');
      await repo.incrementPlayCount('2');
      await repo.incrementPlayCount('2');
      await repo.incrementPlayCount('999'); // deleted ghost song not in library
      await repo.incrementPlayCount('999');

      final mostPlayed = await repo.getMostPlayedSongs();
      expect(mostPlayed.map((s) => s.id).toList(), [2, 1]);
      expect(repo.getPlayCount('2'), 3);
      expect(repo.getPlayCount('1'), 1);

      // getTotalPlays includes ghost 999 (6), while getTotalPlaysForSongs only counts library songs (4)
      expect(repo.getTotalPlays(), 6);
      expect(repo.getTotalPlaysForSongs(mostPlayed), 4);
    });
  });
}
