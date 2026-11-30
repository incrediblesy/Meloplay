import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/backup_service.dart';

void main() {
  group('BackupService serialization', () {
    test('encodeBackup and decodeBackup roundtrip all fields', () {
      const payload = BackupPayload(
        version: 1,
        exportedAt: '2026-11-30T12:00:00.000Z',
        favoriteIds: ['10', '20', '30'],
        playCounts: {'10': 5, '20': 12},
        settings: {'theme': 'Emerald', 'amoledBlack': true},
        playlists: [
          BackupPlaylist(
            name: 'Chill',
            songs: [
              {'_id': 10, 'title': 'Track A'},
            ],
          ),
        ],
      );

      final encoded = BackupService.encodeBackup(payload);
      final decoded = BackupService.decodeBackup(encoded);

      expect(decoded.version, 1);
      expect(decoded.exportedAt, '2026-11-30T12:00:00.000Z');
      expect(decoded.favoriteIds, ['10', '20', '30']);
      expect(decoded.playCounts, {'10': 5, '20': 12});
      expect(decoded.settings['theme'], 'Emerald');
      expect(decoded.settings['amoledBlack'], true);
      expect(decoded.playlists, hasLength(1));
      expect(decoded.playlists.first.name, 'Chill');
      expect(decoded.playlists.first.songs.first['title'], 'Track A');
    });

    test('decodeBackup throws FormatException on non-map JSON', () {
      expect(
        () => BackupService.decodeBackup('[1, 2, 3]'),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
