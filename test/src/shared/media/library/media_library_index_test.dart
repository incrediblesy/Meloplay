import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/library/media_library_index.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';

import '../../../../helpers/fake_storage.dart';

class _CountingMediaLibrary extends MediaLibrary {
  int queryCount = 0;
  List<SongModel> songs = const [];
  Completer<List<SongModel>>? pending;

  @override
  Stream<void> get onLibraryChanged => const Stream.empty();

  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async {
    queryCount++;
    if (pending != null) return pending!.future;
    return songs;
  }
}

void main() {
  group('MediaLibraryIndex', () {
    test(
      'coalesces concurrent getSnapshot calls into a single query',
      () async {
        final media = _CountingMediaLibrary();
        final completer = Completer<List<SongModel>>();
        media.pending = completer;
        final storage = FakeAppStorage();
        final index = MediaLibraryIndex(
          mediaLibrary: media,
          storage: storage,
          listenToChanges: false,
        );

        final f1 = index.getSnapshot();
        final f2 = index.getSnapshot();
        final f3 = index.getSnapshot();

        completer.complete([
          SongModel({
            '_id': 1,
            'title': 'Alpha',
            'album_id': 10,
            'artist_id': 20,
            'duration': 180000,
            '_size': 4096000,
            '_data': '/music/alpha.mp3',
          }),
        ]);

        final results = await Future.wait([f1, f2, f3]);
        expect(media.queryCount, 1);
        expect(results[0].filteredSongs, hasLength(1));
        expect(results[0].filteredByAlbumId[10]?.single.id, 1);
        expect(results[0].filteredByArtistId[20]?.single.id, 1);
        expect(results[1].version, results[0].version);
      },
    );

    test(
      're-filters in memory on scan filter change with zero extra queries',
      () async {
        final media = _CountingMediaLibrary()
          ..songs = [
            SongModel({
              '_id': 1,
              'title': 'Short Clip',
              'duration': 5000,
              '_size': 50000,
              '_data': '/music/short.mp3',
            }),
            SongModel({
              '_id': 2,
              'title': 'Full Track',
              'duration': 200000,
              '_size': 5000000,
              '_data': '/music/full.mp3',
            }),
          ];
        final storage = FakeAppStorage();
        final index = MediaLibraryIndex(
          mediaLibrary: media,
          storage: storage,
          listenToChanges: false,
        );

        final snap1 = await index.getSnapshot();
        expect(media.queryCount, 1);
        expect(snap1.rawSongs, hasLength(2));
        expect(snap1.filteredSongs, hasLength(2));

        // Enable 30s minimum duration filter -> rebuilds filtered view with 0 queries.
        await storage.setValue(HiveBox.minSongDurationKey, 30);
        final snap2 = await index.getSnapshot();
        expect(media.queryCount, 1);
        expect(snap2.rawSongs, hasLength(2));
        expect(snap2.filteredSongs.map((s) => s.id).toList(), [2]);
        expect(snap2.version, greaterThan(snap1.version));

        // Explicit invalidate triggers a fresh query.
        index.invalidate();
        await index.getSnapshot();
        expect(media.queryCount, 2);
      },
    );

    test(
      'invalidation during an in-flight query never caches stale results',
      () async {
        final media = _CountingMediaLibrary();
        final completer = Completer<List<SongModel>>();
        media.pending = completer;
        final storage = FakeAppStorage();
        final index = MediaLibraryIndex(
          mediaLibrary: media,
          storage: storage,
          listenToChanges: false,
        );

        final staleFuture = index.getSnapshot();
        index.invalidate();
        completer.complete([
          SongModel({
            '_id': 1,
            'title': 'Old Track',
            '_data': '/music/old.mp3',
          }),
        ]);
        await staleFuture;

        media.pending = null;
        media.songs = [
          SongModel({
            '_id': 2,
            'title': 'New Track',
            '_data': '/music/new.mp3',
          }),
        ];
        final fresh = await index.getSnapshot();
        expect(media.queryCount, 2);
        expect(fresh.filteredSongs.map((s) => s.id).toList(), [2]);
      },
    );
  });
}
