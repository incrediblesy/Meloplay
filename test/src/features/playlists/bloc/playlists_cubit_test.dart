import 'dart:async';

import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';

class _FakePlaylistDB implements PlaylistDB {
  final List<Playlist> _items = [];
  int _nextId = 1;
  final additions = <(int, int)>[];

  @override
  Future<void> addToPlaylist(int playlistId, SongModel song) async {
    additions.add((playlistId, song.id));
  }

  @override
  Future<void> addMultipleToPlaylist(
    int playlistId,
    List<SongModel> songs,
  ) async {
    for (final song in songs) {
      additions.add((playlistId, song.id));
    }
  }

  @override
  Future<List<Playlist>> getPlaylists() async => List.of(_items);

  @override
  Future<int> createPlaylist(String name) async {
    final id = _nextId++;
    _items.add(Playlist(id: id, playlist: name, numOfSongs: 0));
    return id;
  }

  @override
  Future<bool> deletePlaylist(int playlistId) async {
    _items.removeWhere((p) => p.id == playlistId);
    return true;
  }

  @override
  Future<bool> renamePlaylist(int playlistId, String newName) async {
    final idx = _items.indexWhere((p) => p.id == playlistId);
    if (idx != -1) {
      _items[idx] = Playlist(
        id: playlistId,
        playlist: newName,
        numOfSongs: _items[idx].numOfSongs,
      );
      return true;
    }
    return false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RacingPlaylistDB implements PlaylistDB {
  final List<Playlist> _items = [];
  int _nextId = 1;
  final Completer<void> releaseFailure = Completer<void>();

  @override
  Future<List<Playlist>> getPlaylists() async => List.of(_items);

  @override
  Future<int> createPlaylist(String name) async {
    if (name == 'Bad') {
      await releaseFailure.future;
      throw StateError('disk failure');
    }
    final id = _nextId++;
    _items.add(Playlist(id: id, playlist: name, numOfSongs: 0));
    return id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('PlaylistsCubit', () {
    late _FakePlaylistDB db;
    late PlaylistsCubit cubit;

    setUp(() {
      db = _FakePlaylistDB();
      cubit = PlaylistsCubit(dbService: db);
    });

    tearDown(() => cubit.close());

    test('create-and-add uses the new ID when playlist names match', () async {
      final original = await db.createPlaylist('Favorites');
      final created = await cubit.createPlaylistWithSongs('Favorites', [
        SongModel({'_id': 42, 'title': 'Track'}),
      ]);

      expect(created, isNotNull);
      expect(created, isNot(original));
      expect(db.additions, [(created, 42)]);
    });
    test(
      'createPlaylist, queryPlaylists, and deletePlaylist update state',
      () async {
        await cubit.createPlaylist('Workout');
        expect(cubit.state, isA<PlaylistsLoaded>());
        final loaded = cubit.state as PlaylistsLoaded;
        expect(loaded.playlists.length, 1);
        expect(loaded.playlists.first.playlist, 'Workout');

        await cubit.deletePlaylist(loaded.playlists.first.id);
        expect(cubit.state, isA<PlaylistsLoaded>());
        expect((cubit.state as PlaylistsLoaded).playlists, isEmpty);
      },
    );

    test(
      'a slow failing mutation cannot overwrite a newer successful mutation',
      () async {
        final fake = _RacingPlaylistDB();
        final racingCubit = PlaylistsCubit(dbService: fake);
        addTearDown(racingCubit.close);

        final bad = racingCubit.createPlaylist('Bad');
        await Future<void>.delayed(Duration.zero);
        final good = racingCubit.createPlaylist('Good');
        await Future<void>.delayed(Duration.zero);
        fake.releaseFailure.complete();
        await Future.wait([bad, good]);

        expect(racingCubit.state, isA<PlaylistsLoaded>());
        final loaded = racingCubit.state as PlaylistsLoaded;
        expect(loaded.playlists.map((p) => p.playlist), ['Good']);
      },
    );

    test('renamePlaylist emits PlaylistUpdated', () async {
      await cubit.createPlaylist('Chill');
      final id = (cubit.state as PlaylistsLoaded).playlists.first.id;

      await cubit.renamePlaylist(id, 'Late Night');
      expect(cubit.state, isA<PlaylistUpdated>());

      await cubit.queryPlaylists();
      expect(
        (cubit.state as PlaylistsLoaded).playlists.first.playlist,
        'Late Night',
      );
    });
  });
}
