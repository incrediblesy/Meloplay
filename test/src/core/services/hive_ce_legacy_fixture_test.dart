import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Hive CE reads boxes created by the previous Hive engine', () async {
    final directory = await Directory.systemTemp.createTemp(
      'hive-v2-compatibility-',
    );
    try {
      for (final name in ['mybox', 'playlists_box', 'playlist_songs_box']) {
        await File('test/fixtures/hive_v2_2_3/$name.hive')
            .copy('${directory.path}${Platform.pathSeparator}$name.hive');
      }

      Hive.init(directory.path);
      final settings = await Hive.openBox<dynamic>('myBox');
      expect(settings.get('favoriteSongs'), [12, 34]);
      expect(settings.get('lastPlayedTrackId'), 34);
      expect(settings.get('user_lyrics_override_34'), contains('Fixture'));
      expect(settings.get('pendingPlaybackJournal'), isNotEmpty);

      final playlists = await Hive.openBox<dynamic>('playlists_box');
      final manual = (playlists.get(7) as Map).cast<String, Object?>();
      final smart = (playlists.get(12) as Map).cast<String, Object?>();
      expect(manual['name'], 'Fixture manual');
      expect(smart['isSmart'], isTrue);

      final songs = await Hive.openBox<dynamic>('playlist_songs_box');
      expect(songs.get('7'), [12, 34, 9999]);

      await settings.put('postUpgradeWrite', true);
      await Hive.close();

      Hive.init(directory.path);
      final reopened = await Hive.openBox<dynamic>('myBox');
      expect(reopened.get('postUpgradeWrite'), isTrue);
      expect(reopened.get('favoriteSongs'), [12, 34]);
      await Hive.close();
    } finally {
      await directory.delete(recursive: true);
    }
  });
}
