import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/library/bloc/scan/scan_cubit.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

import '../../../../helpers/fake_storage.dart';

class _FakeAudioQuery extends MediaLibrary {
  _FakeAudioQuery(this._songs);

  final List<SongModel> _songs;

  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async {
    return List<SongModel>.from(_songs);
  }
}

SongModel _song({
  required int id,
  required String title,
  required String data,
  int duration = 180000,
  int size = 5 * 1024 * 1024,
}) {
  return SongModel({
    '_id': id,
    'title': title,
    '_data': data,
    'duration': duration,
    '_size': size,
    'artist': 'Artist',
    'album': 'Album',
  });
}

void main() {
  group('ScanCubit', () {
    late FakeAppStorage storage;
    late ScanCubit cubit;

    setUp(() {
      storage = FakeAppStorage();
      cubit = ScanCubit(storage: storage);
    });

    tearDown(() async {
      await cubit.close();
    });

    test('persists minDurationSec and minSizeKb', () async {
      expect(cubit.minDurationSec, 0);
      expect(cubit.minSizeKb, 0);

      await cubit.setDuration(30);
      await cubit.setSize(100);

      expect(cubit.minDurationSec, 30);
      expect(cubit.minSizeKb, 100);
      expect(
        storage.getValue<int>(HiveBox.minSongDurationKey, defaultValue: 0),
        30,
      );
      expect(
        storage.getValue<int>(HiveBox.minSongSizeKey, defaultValue: 0),
        100,
      );
    });

    test('toggles and clears excluded folders', () async {
      const whatsapp = '/storage/emulated/0/WhatsApp/Media/WhatsApp Audio';
      const recordings = '/storage/emulated/0/Recordings';

      expect(cubit.excludedFolders, isEmpty);

      await cubit.toggleFolderExcluded(whatsapp);
      expect(cubit.excludedFolders, [whatsapp]);

      await cubit.toggleFolderExcluded(recordings);
      expect(cubit.excludedFolders, [whatsapp, recordings]);

      // Toggling again removes it
      await cubit.toggleFolderExcluded(whatsapp);
      expect(cubit.excludedFolders, [recordings]);

      await cubit.clearExcludedFolders();
      expect(cubit.excludedFolders, isEmpty);
    });
  });

  group('LibraryRepository folder blacklist filtering', () {
    test(
      'excludes songs in blacklisted folders while keeping others',
      () async {
        final storage = FakeAppStorage();
        await storage.setValue(HiveBox.excludedFoldersKey, [
          '/storage/emulated/0/WhatsApp/Audio',
        ]);

        final songs = [
          _song(
            id: 1,
            title: 'Track 1',
            data: '/storage/emulated/0/Music/track1.mp3',
          ),
          _song(
            id: 2,
            title: 'Voice Note',
            data: '/storage/emulated/0/WhatsApp/Audio/ptt.opus',
          ),
          _song(
            id: 3,
            title: 'Track 2',
            data: '/storage/emulated/0/Downloads/track2.mp3',
          ),
        ];

        final repo = LibraryRepository(
          audioQuery: _FakeAudioQuery(songs),
          storage: storage,
        );

        final filtered = await repo.getSongs();
        expect(filtered.map((s) => s.id), [1, 3]);

        final unfiltered = await repo.getAllSongsUnfiltered();
        expect(unfiltered.map((s) => s.id), [1, 2, 3]);
      },
    );
  });
}
