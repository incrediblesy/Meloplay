import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/helpers/m3u_helper.dart';
import 'package:meloplay/src/core/media/media_library.dart';

void main() {
  group('M3uHelper', () {
    test('encode generates valid EXTM3U and parsePaths recovers paths', () {
      final songs = [
        SongModel({
          '_id': 1,
          'title': 'Midnight City',
          'artist': 'M83',
          'duration': 243000,
          '_data': '/storage/emulated/0/Music/midnight.mp3',
        }),
        SongModel({
          '_id': 2,
          'title': 'Intro',
          'artist': 'The xx',
          'duration': 127000,
          '_data': '/storage/emulated/0/Music/intro.flac',
        }),
      ];

      final m3u = M3uHelper.encode(songs);
      expect(m3u, startsWith('#EXTM3U'));
      expect(m3u, contains('#EXTINF:243,M83 - Midnight City'));

      final paths = M3uHelper.parsePaths(m3u);
      expect(paths, [
        '/storage/emulated/0/Music/midnight.mp3',
        '/storage/emulated/0/Music/intro.flac',
      ]);
    });
  });
}
