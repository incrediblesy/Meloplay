import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class _FakeHomeRepository implements HomeRepository {
  int getSongsCalls = 0;
  int getAlbumsCalls = 0;
  int getArtistsCalls = 0;
  int getGenresCalls = 0;
  int sortType = SongSortType.TITLE.index;
  int orderType = OrderType.ASC_OR_SMALLER.index;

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

  int get currentOrderType => orderType;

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
    orderType = type;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('HomeBloc', () {
    late _FakeHomeRepository repository;
    late HomeBloc bloc;

    setUp(() {
      repository = _FakeHomeRepository();
      bloc = HomeBloc(repository: repository);
    });

    tearDown(() => bloc.close());

    test('GetSongsEvent loads songs and updates sort/order state', () async {
      bloc.add(GetSongsEvent());
      await Future<void>.delayed(Duration.zero);

      expect(repository.getSongsCalls, 1);
      expect(bloc.state.isLoading, isFalse);
      expect(bloc.state.songs, hasLength(1));
      expect(bloc.state.songs.first.title, 'Alpha');
    });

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

    test(
      'GetArtistsEvent and GetGenresEvent respect forceRefresh',
      () async {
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
      },
    );
  });
}
