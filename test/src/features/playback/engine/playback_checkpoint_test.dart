import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/playback/engine/playback_checkpoint.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('PlaybackCheckpoint', () {
    test('persists track and position in one atomic snapshot', () async {
      final storage = FakeAppStorage();
      final checkpoint = PlaybackCheckpoint(storage);
      final song = SongModel({'_id': 7, 'title': 'Track'});

      await checkpoint.saveCheckpoint(
        trackId: '7',
        includeTrack: true,
        position: const Duration(milliseconds: 1234),
      );

      expect(checkpoint.savedTrackId, '7');
      expect(
        checkpoint.resumePosition(song, checkpoint.savedTrackId),
        const Duration(milliseconds: 1234),
      );
      expect(storage.getNullable<String>(HiveBox.lastPlayedTrackIdKey), isNull);
      expect(storage.getNullable<int>(HiveBox.lastPlayedPositionMsKey), isNull);

      await checkpoint.saveCheckpoint(
        includeTrack: false,
        position: const Duration(milliseconds: 500),
      );
      expect(checkpoint.savedTrackId, '7');
      expect(
        checkpoint.resumePosition(song, checkpoint.savedTrackId),
        const Duration(milliseconds: 500),
      );
    });

    test('falls back to legacy keys and ignores malformed snapshots', () async {
      final storage = FakeAppStorage();
      await storage.setValue(HiveBox.lastPlayedTrackIdKey, '9');
      await storage.setValue(HiveBox.lastPlayedPositionMsKey, 2222);
      final checkpoint = PlaybackCheckpoint(storage);
      final song = SongModel({'_id': 9, 'title': 'Legacy'});

      expect(checkpoint.savedTrackId, '9');
      expect(
        checkpoint.resumePosition(song, '9'),
        const Duration(milliseconds: 2222),
      );

      await storage.setValue(HiveBox.lastPlayedCheckpointKey, {
        'trackId': 42,
        'positionMs': 'bad',
      });
      expect(checkpoint.savedTrackId, '9');
      expect(
        checkpoint.resumePosition(song, '9'),
        const Duration(milliseconds: 2222),
      );
    });
  });
}
