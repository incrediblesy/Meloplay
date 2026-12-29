import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_queries.dart';

void main() {
  test(
    'malformed playlist records are skipped without mutating the box',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'playlist_queries',
      );
      addTearDown(() => directory.delete(recursive: true));
      Hive.init(directory.path);
      final box = await Hive.openBox<dynamic>('playlist_queries_test');
      addTearDown(() async {
        if (box.isOpen) await box.close();
      });

      await box.put(1, {
        'name': 'Good',
        'songCount': 0,
        'isSmart': false,
        'createdAt': '2026-01-01',
      });
      await box.put(2, {'name': 42, 'isSmart': 'yes'});
      await box.put(3, 'not-a-map');
      await box.put('bad-key', {'name': 'Ignored key'});
      await box.put(4, {
        'name': 'Empty name',
        'isSmart': true,
        'smartDefinition': <String, Object?>{},
      });

      final queries = PlaylistQueries(
        () => box,
        (_) => const <int>[],
        () async => const [],
      );
      final playlists = await queries.getPlaylists();
      expect(playlists.map((p) => p.playlist), ['Empty name', 'Good']);
      expect(playlists.map((p) => p.id), [4, 1]);

      // Side-effect-free read: malformed records remain untouched for recovery.
      expect(box.get(2), isNotNull);
      expect(box.get(3), 'not-a-map');
      expect(box.get('bad-key'), isNotNull);
    },
  );
}
