import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/features/search/data/repositories/search_repository.dart';

import '../../../../../helpers/fake_storage.dart';

class _FakeMediaLibrary extends MediaLibrary {
  _FakeMediaLibrary({
    required this.songs,
    required this.albums,
    required this.artists,
    required this.genres,
  });

  final List<SongModel> songs;
  final List<AlbumModel> albums;
  final List<ArtistModel> artists;
  final List<GenreModel> genres;

  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async => songs;

  @override
  Future<List<AlbumModel>> queryAlbums() async => albums;

  @override
  Future<List<ArtistModel>> queryArtists() async => artists;

  @override
  Future<List<GenreModel>> queryGenres() async => genres;

  @override
  Future<List<SongModel>> searchSongs(String query) async => songs;

  @override
  Future<List<AlbumModel>> searchAlbums(String query) async => albums;

  @override
  Future<List<ArtistModel>> searchArtists(String query) async => artists;

  @override
  Future<List<GenreModel>> searchGenres(String query) async => genres;
}

void main() {
  group('Scan filters across SearchRepository & LibraryRepository', () {
    late FakeAppStorage storage;
    late _FakeMediaLibrary media;

    setUp(() {
      storage = FakeAppStorage();
      media = _FakeMediaLibrary(
        songs: [
          SongModel({
            '_id': 1,
            'title': 'Good Song',
            'artist': 'Artist A',
            'artist_id': 10,
            'album': 'Album 1',
            'album_id': 100,
            'genre': 'Rock',
            'genre_id': null, // Simulates Android API < 30
            '_data': '/storage/Music/good.mp3',
            'duration': 180000,
            '_size': 5000000,
          }),
          SongModel({
            '_id': 2,
            'title': 'Voice Note',
            'artist': 'Artist B',
            'artist_id': 20,
            'album': 'Album 2',
            'album_id': 200,
            'genre': 'Voice',
            'genre_id': null,
            '_data': '/storage/WhatsApp/voice.mp3',
            'duration': 180000,
            '_size': 5000000,
          }),
        ],
        albums: [
          AlbumModel({'_id': 100, 'album': 'Album 1', 'numsongs': 1}),
          AlbumModel({'_id': 200, 'album': 'Album 2', 'numsongs': 1}),
        ],
        artists: [
          ArtistModel({
            '_id': 10,
            'artist': 'Artist A',
            'number_of_tracks': 2,
            'number_of_albums': 3,
          }),
          ArtistModel({
            '_id': 20,
            'artist': 'Artist B',
            'number_of_tracks': 1,
            'number_of_albums': 1,
          }),
        ],
        genres: [
          GenreModel({'_id': 1, 'name': 'Rock', 'num_of_songs': 1}),
          GenreModel({'_id': 2, 'name': 'Voice', 'num_of_songs': 1}),
        ],
      );
    });

    test(
      'SearchRepository excludes blacklisted folders from all result types',
      () async {
        await storage.setValue(HiveBox.excludedFoldersKey, [
          '/storage/WhatsApp',
        ]);

        final repo = SearchRepository(audioQuery: media, storage: storage);
        final result = await repo.search('a');

        expect(result.songs.map((s) => s.id).toList(), [1]);
        expect(result.albums.map((a) => a.id).toList(), [100]);
        expect(result.artists.map((a) => a.id).toList(), [10]);
        expect(result.genres.map((g) => g.genre).toList(), ['Rock']);
      },
    );

    test('LibraryRepository.getGenres filters by name on API < 30 and returns empty when all songs filtered', () async {
      await storage.setValue(HiveBox.excludedFoldersKey, ['/storage/WhatsApp']);
      final homeRepo = LibraryRepository(audioQuery: media, storage: storage);

      final genres = await homeRepo.getGenres();
      expect(genres.map((g) => g.genre).toList(), ['Rock']);

      // Exclude all folders -> must return empty, NOT unfiltered genres.
      await storage.setValue(HiveBox.excludedFoldersKey, [
        '/storage/WhatsApp',
        '/storage/Music',
      ]);
      expect(await homeRepo.getGenres(), isEmpty);
    });

    test('LibraryRepository.getArtists recalculates number_of_albums under active filters', () async {
      await storage.setValue(HiveBox.excludedFoldersKey, ['/storage/WhatsApp']);
      final homeRepo = LibraryRepository(audioQuery: media, storage: storage);

      final artists = await homeRepo.getArtists();
      expect(artists.single.id, 10);
      expect(artists.single.numberOfTracks, 1);
      expect(artists.single.numberOfAlbums, 1);
    });
  });
}
