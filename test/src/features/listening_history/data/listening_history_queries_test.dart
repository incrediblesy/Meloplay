import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/listening_history/data/listening_history_queries.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

import '../../../../helpers/fake_storage.dart';

class _FakeMediaLibrary implements MediaLibrary {
  _FakeMediaLibrary(this.songs);

  final List<SongModel> songs;
  int queryCount = 0;

  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async {
    queryCount++;
    return songs;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SongModel _song(int id, String title) => SongModel({
  '_id': id,
  'title': title,
  'artist': 'Artist',
  '_data': '/music/$id.mp3',
});

void main() {
  group('ListeningHistoryQueries', () {
    late FakeAppStorage storage;
    late _FakeMediaLibrary mediaLibrary;
    late ListeningHistoryQueries queries;

    setUp(() {
      storage = FakeAppStorage();
      mediaLibrary = _FakeMediaLibrary([
        _song(1, 'One'),
        _song(2, 'Two'),
        _song(3, 'Three'),
      ]);
      queries = ListeningHistoryQueries(
        storage: storage,
        mediaLibrary: mediaLibrary,
      );
    });

    test(
      'ranks available tracks by period and respects the result limit',
      () async {
        await storage.setValue(HiveBox.playCountsKey, {
          '1': 2,
          '2': 5,
          '999': 8,
        });

        final result = await queries.getMostPlayedSongs(limit: 1);

        expect(result.map((song) => song.id), [2]);
        expect(mediaLibrary.queryCount, 1);
        expect(queries.getTotalPlays(), 15);
        expect(queries.getTotalPlaysForSongs(result), 5);
      },
    );

    test('returns the lifetime listening summary', () async {
      await storage.setValue(HiveBox.lifetimeListeningSecondsKey, 90);
      await storage.setValue(HiveBox.lifetimeListeningPlaysKey, 2);

      final summary = queries.getListeningStats(ListeningStatsPeriod.allTime);

      expect(summary.listeningDuration, const Duration(seconds: 90));
      expect(summary.plays, 2);
    });
  });
}
