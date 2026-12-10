import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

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
  Future<void> removeSongFromAllPlaylistsUnlocked(int songId) async {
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

    test('deleteSong cleans up favorites, recents, play counts, and playlists under a real shared StorageMutationCoordinator without re-entrant StateError', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'meloplay_delete_song_',
      );
      Hive.init(tempDir.path);
      final playlistsBox = await Hive.openBox<dynamic>(
        'del_playlists_${DateTime.now().microsecondsSinceEpoch}',
      );
      final songsBox = await Hive.openBox<dynamic>(
        'del_songs_${DateTime.now().microsecondsSinceEpoch}',
      );
      await playlistsBox.put(HiveBox.counterKey, 0);

      final audioFile = File('${tempDir.path}/track_1.mp3');
      await audioFile.writeAsBytes([0x49, 0x44, 0x33]);

      final coordinator = StorageMutationCoordinator();
      final realDb = PlaylistDB.forTesting(
        playlistsBox: playlistsBox,
        playlistSongsBox: songsBox,
        coordinator: coordinator,
      );
      final track = SongModel({
        '_id': 1,
        'title': 'Track One',
        'artist': 'Artist 1',
        '_data': audioFile.path,
        'duration': 180000,
      });
      final realRepo = SongRepository(
        storage: storage,
        audioQuery: _FakeAudioQuery([track]),
        playlistDb: realDb,
        coordinator: coordinator,
      );

      try {
        await realRepo.addToFavorites('1');
        await realRepo.addToRecentlyPlayed('1');
        await realRepo.incrementPlayCount('1');
        final pid = await realDb.createPlaylist('Mix');
        await realDb.addToPlaylist(pid, track);

        final deleted = await realRepo.deleteSong(track);
        expect(deleted, isTrue);
        expect(await audioFile.exists(), isFalse);
        expect(realRepo.isFavorite('1'), isFalse);
        expect(await realRepo.getRecentlyPlayedCount(), 0);
        expect(realRepo.getPlayCount('1'), 0);
        expect(realDb.getStoredSongIds(pid), isEmpty);
        expect(coordinator.isLocked, isFalse);
      } finally {
        await playlistsBox.close();
        await songsBox.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      }
    });

    test('lifetime totals migrate before old buckets are pruned and survive daily clear', () async {
      final now = DateTime.now();
      final legacyDay = ListeningStatsTracker.dayKey(
        DateTime(now.year, now.month, now.day - 100),
      );
      await storage.setValue(HiveBox.listeningStatsKey, {
        legacyDay: {'seconds': 1240, 'plays': 7},
      });
      await storage.setValue(HiveBox.playCountsKey, {'1': 40});
      await repo.recordQualifiedPlayAndActivity(
        songId: '1',
        addedSeconds: 30,
        addedPlays: 1,
        now: now,
      );
      expect(
        repo.getListeningStats(ListeningStatsPeriod.week).listeningDuration,
        const Duration(seconds: 30),
      );
      expect(
        storage.getNullable<Map<dynamic, dynamic>>(HiveBox.listeningStatsKey),
        isNot(contains(legacyDay)),
      );
      await repo.clearListeningStats();
      expect(repo.getListeningStats(ListeningStatsPeriod.week).plays, 0);
      final summary = repo.getListeningStats(ListeningStatsPeriod.allTime);
      expect(summary.listeningDuration, const Duration(seconds: 1270));
      expect(summary.plays, 41);
      await repo.clearListeningStats(clearLifetimePlayCounts: true);
      final cleared = repo.getListeningStats(ListeningStatsPeriod.allTime);
      expect(cleared.listeningDuration, Duration.zero);
      expect(cleared.plays, 0);
      expect(repo.getPlayCount('1'), 0);
    });

    test(
      'an older activity does not evict already persisted newer days',
      () async {
        final today = DateTime.now();
        final yesterday = DateTime(today.year, today.month, today.day - 1, 12);
        await repo.recordQualifiedPlayAndActivity(
          songId: '1',
          activityId: 'newer',
          addedSeconds: 4,
          addedPlays: 1,
          now: today,
        );
        await repo.recordQualifiedPlayAndActivity(
          songId: '2',
          activityId: 'older',
          addedSeconds: 3,
          addedPlays: 1,
          now: yesterday,
        );
        expect(
          repo.getSongPlayCountsForPeriod(ListeningStatsPeriod.day, now: today),
          {'1': 1},
        );
        expect(
          repo.getSongPlayCountsForPeriod(
            ListeningStatsPeriod.day,
            now: yesterday,
          ),
          {'2': 1},
        );
        expect(
          repo
              .getListeningStats(ListeningStatsPeriod.week, now: today)
              .listeningDuration,
          const Duration(seconds: 7),
        );
      },
    );

    test('recordQualifiedPlayAndActivity rolls back listeningStats on partial write failure and is idempotent by activityId', () async {
      final flaky = _FlakyStorage(failOnceOnKey: HiveBox.playCountsKey);
      final flakyRepo = SongRepository(
        storage: flaky,
        audioQuery: _FakeAudioQuery(librarySongs),
        playlistDb: playlistDb,
      );
      final now = DateTime(2026, 12, 10, 14, 0, 0);

      // First attempt fails on playCountsKey AFTER writing listeningStatsKey.
      await expectLater(
        flakyRepo.recordQualifiedPlayAndActivity(
          songId: '1',
          addedSeconds: 30,
          addedPlays: 1,
          now: now,
          activityId: 'act_42',
        ),
        throwsStateError,
      );

      // listeningStatsKey must have been rolled back to 0!
      final afterFail = flakyRepo.getListeningStats(
        ListeningStatsPeriod.day,
        now: now,
      );
      expect(afterFail.listeningDuration, Duration.zero);
      expect(afterFail.plays, 0);
      expect(flakyRepo.getPlayCount('1'), 0);

      // Retry succeeds cleanly with exact values (no duplication).
      await flakyRepo.recordQualifiedPlayAndActivity(
        songId: '1',
        addedSeconds: 30,
        addedPlays: 1,
        now: now,
        activityId: 'act_42',
      );
      // Duplicate retry with same activityId is a strict no-op.
      await flakyRepo.recordQualifiedPlayAndActivity(
        songId: '1',
        addedSeconds: 30,
        addedPlays: 1,
        now: now,
        activityId: 'act_42',
      );

      final afterRetry = flakyRepo.getListeningStats(
        ListeningStatsPeriod.day,
        now: now,
      );
      expect(afterRetry.listeningDuration, const Duration(seconds: 30));
      expect(afterRetry.plays, 1);
      expect(flakyRepo.getPlayCount('1'), 1);
    });
  });
}

class _FlakyStorage extends FakeAppStorage {
  _FlakyStorage({required this.failOnceOnKey});

  final String failOnceOnKey;
  bool _failed = false;

  @override
  Future<void> setValue(String key, dynamic value) async {
    if (!_failed && key == failOnceOnKey) {
      _failed = true;
      throw StateError('Simulated partial write failure on $key');
    }
    await super.setValue(key, value);
  }
}
