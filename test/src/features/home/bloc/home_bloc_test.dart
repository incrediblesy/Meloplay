import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class _FakeLibraryRepository implements LibraryRepository {
  int getSongsCalls = 0;
  int getAlbumsCalls = 0;
  int getArtistsCalls = 0;
  int getGenresCalls = 0;
  int sortType = SongSortField.title.index;
  int sortOrder = SortOrder.ascending.index;

  final List<SongModel> songsToReturn = [
    SongModel({'_id': 1, 'title': 'Alpha', '_data': '/music/a.mp3'}),
  ];
  final List<AlbumModel> albumsToReturn = [
    AlbumModel({'_id': 10, 'album': 'Album A', 'numsongs': 3}),
  ];
  final List<ArtistModel> artistsToReturn = [
    ArtistModel({'_id': 20, 'artist': 'Artist A', 'number_of_tracks': 2}),
  ];
  final List<GenreModel> genresToReturn = [
    GenreModel({'_id': 30, 'name': 'Rock'}),
  ];

  @override
  int get currentSortType => sortType;

  @override
  int get currentOrderType => sortOrder;

  @override
  Future<void> sortSongs(int sortField, int sortOrder) async {
    sortType = sortField;
    this.sortOrder = sortOrder;
  }

  @override
  Future<List<SongModel>> getSongs() async {
    getSongsCalls++;
    return songsToReturn;
  }

  @override
  Future<List<AlbumModel>> getAlbums() async {
    getAlbumsCalls++;
    return albumsToReturn;
  }

  @override
  Future<List<ArtistModel>> getArtists() async {
    getArtistsCalls++;
    return artistsToReturn;
  }

  @override
  Future<List<GenreModel>> getGenres() async {
    getGenresCalls++;
    return genresToReturn;
  }

  Future<void> setSortType(int type) async {
    sortType = type;
  }

  Future<void> setOrderType(int type) async {
    sortOrder = type;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('LibraryBloc', () {
    late _FakeLibraryRepository repository;
    late LibraryBloc bloc;

    setUp(() {
      repository = _FakeLibraryRepository();
      bloc = LibraryBloc(repository: repository);
    });

    tearDown(() => bloc.close());

    test('GetSongsEvent loads songs and updates sort/order state', () async {
      bloc.add(GetSongsEvent());
      await Future<void>.delayed(Duration.zero);

      expect(repository.getSongsCalls, 1);
      expect(bloc.state.isLoading, isFalse);
      expect(bloc.state.songs, hasLength(1));
      expect(bloc.state.songs.first.title, 'Alpha');
      expect(bloc.state.sortOrder, SortOrder.ascending.index);
    });

    test(
      'direction changes even when sorting returns the same song list',
      () async {
        bloc.add(GetSongsEvent());
        await Future<void>.delayed(Duration.zero);
        final songs = bloc.state.songs;
        bloc.add(
          SortSongsEvent(SongSortField.title.index, SortOrder.descending.index),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.songs, same(songs));
        expect(repository.sortOrder, SortOrder.descending.index);
        expect(bloc.state.sortOrder, SortOrder.descending.index);
      },
    );

    test(
      'GetAlbumsEvent skips cached reload unless forceRefresh is true',
      () async {
        bloc.add(GetAlbumsEvent());
        await Future<void>.delayed(Duration.zero);
        expect(repository.getAlbumsCalls, 1);
        expect(bloc.state.albums, hasLength(1));

        bloc.add(GetAlbumsEvent());
        await Future<void>.delayed(Duration.zero);
        expect(repository.getAlbumsCalls, 1);

        bloc.add(GetAlbumsEvent(forceRefresh: true));
        await Future<void>.delayed(Duration.zero);
        expect(repository.getAlbumsCalls, 2);
      },
    );

    test('GetArtistsEvent and GetGenresEvent respect forceRefresh', () async {
      bloc.add(GetArtistsEvent());
      bloc.add(GetGenresEvent());
      await Future<void>.delayed(Duration.zero);
      expect(repository.getArtistsCalls, 1);
      expect(repository.getGenresCalls, 1);

      bloc.add(GetArtistsEvent());
      bloc.add(GetGenresEvent());
      await Future<void>.delayed(Duration.zero);
      expect(repository.getArtistsCalls, 1);
      expect(repository.getGenresCalls, 1);

      bloc.add(GetArtistsEvent(forceRefresh: true));
      bloc.add(GetGenresEvent(forceRefresh: true));
      await Future<void>.delayed(Duration.zero);
      expect(repository.getArtistsCalls, 2);
      expect(repository.getGenresCalls, 2);
    });
  });
}
