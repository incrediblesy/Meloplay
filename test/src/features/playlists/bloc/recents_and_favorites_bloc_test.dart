import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/library/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/listening_history/bloc/recents/recents_bloc.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class _FakeSongRepository implements SongRepository {
  bool shouldThrow = false;
  bool cleared = false;

  final List<SongModel> recents = [
    SongModel({'_id': 1, 'title': 'Recent Track', '_data': '/music/r.mp3'}),
  ];
  final List<SongModel> favorites = [
    SongModel({'_id': 2, 'title': 'Fav Track', '_data': '/music/f.mp3'}),
  ];

  @override
  Future<List<SongModel>> getRecentlyPlayedSongs() async {
    if (shouldThrow) throw Exception('recents error');
    return cleared ? const [] : recents;
  }

  @override
  Future<void> clearRecentlyPlayed() async {
    cleared = true;
  }

  @override
  Future<List<SongModel>> getFavoriteSongs() async {
    if (shouldThrow) throw Exception('favorites error');
    return favorites;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('RecentsBloc', () {
    late _FakeSongRepository repository;
    late RecentsBloc bloc;

    setUp(() {
      repository = _FakeSongRepository();
      bloc = RecentsBloc(repository: repository);
    });

    tearDown(() => bloc.close());

    test('FetchRecents loads songs and ClearRecents empties state', () async {
      bloc.add(FetchRecents());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state, isA<RecentsLoaded>());
      expect((bloc.state as RecentsLoaded).songs, hasLength(1));

      bloc.add(ClearRecents());
      await Future<void>.delayed(Duration.zero);

      expect(repository.cleared, isTrue);
      expect(bloc.state, isA<RecentsLoaded>());
      expect((bloc.state as RecentsLoaded).songs, isEmpty);
    });
  });

  group('FavoritesBloc', () {
    late _FakeSongRepository repository;
    late FavoritesBloc bloc;

    setUp(() {
      repository = _FakeSongRepository();
      bloc = FavoritesBloc(repository: repository);
    });

    tearDown(() => bloc.close());

    test('FetchFavorites emits FavoritesLoaded on success', () async {
      bloc.add(FetchFavorites());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state, isA<FavoritesLoaded>());
      expect((bloc.state as FavoritesLoaded).favoriteSongs, hasLength(1));
    });

    test('FetchFavorites emits FavoritesError on failure', () async {
      repository.shouldThrow = true;
      bloc.add(FetchFavorites());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state, isA<FavoritesError>());
    });
  });
}
