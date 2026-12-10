import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';

class _FakeSongRepository implements SongRepository {
  bool shouldThrow = false;
  bool deleteResult = true;
  final Set<String> _favorites = {'1'};

  @override
  bool isFavorite(String songId) => _favorites.contains(songId);

  @override
  Stream<Set<String>> get favoritesStream => Stream.value(_favorites);

  @override
  Future<void> toggleFavorite(String songId) async {
    if (shouldThrow) throw Exception('toggle failed');
    if (!_favorites.remove(songId)) {
      _favorites.add(songId);
    }
  }

  @override
  Future<void> addToRecentlyPlayed(String songId) async {
    if (shouldThrow) throw Exception('recents failed');
  }

  @override
  Future<bool> deleteSong(SongModel song) async {
    if (shouldThrow) throw Exception('delete failed');
    return deleteResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('SongBloc', () {
    late _FakeSongRepository repo;
    late SongBloc bloc;

    setUp(() {
      repo = _FakeSongRepository();
      bloc = SongBloc(repository: repo);
    });

    tearDown(() => bloc.close());

    test('ToggleFavorite emits success and failure states', () async {
      bloc.add(ToggleFavorite('2'));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<ToggleFavoriteInProgress>(),
          isA<ToggleFavoriteSuccess>(),
        ]),
      );

      repo.shouldThrow = true;
      bloc.add(ToggleFavorite('2'));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<ToggleFavoriteInProgress>(),
          isA<ToggleFavoriteFailure>(),
        ]),
      );
    });

    test('AddToRecentlyPlayed emits success and error states', () async {
      bloc.add(AddToRecentlyPlayed('1'));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<AddToRecentlyPlayedInProgress>(),
          isA<AddToRecentlyPlayedSuccess>(),
        ]),
      );

      repo.shouldThrow = true;
      bloc.add(AddToRecentlyPlayed('1'));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<AddToRecentlyPlayedInProgress>(),
          isA<AddToRecentlyPlayedError>(),
        ]),
      );
    });

    test('DeleteSong handles deleted, cancelled, and thrown error', () async {
      final song = SongModel({'_id': 1, 'title': 'Track', '_data': '/a.mp3'});

      bloc.add(DeleteSong(song));
      await expectLater(
        bloc.stream,
        emitsInOrder([isA<DeleteSongInProgress>(), isA<DeleteSongSuccess>()]),
      );

      repo.deleteResult = false;
      bloc.add(DeleteSong(song));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<DeleteSongInProgress>(),
          isA<DeleteSongFailure>().having(
            (s) => s.message,
            'message',
            'Deletion cancelled',
          ),
        ]),
      );

      repo.shouldThrow = true;
      bloc.add(DeleteSong(song));
      await expectLater(
        bloc.stream,
        emitsInOrder([isA<DeleteSongInProgress>(), isA<DeleteSongFailure>()]),
      );
    });
  });
}
