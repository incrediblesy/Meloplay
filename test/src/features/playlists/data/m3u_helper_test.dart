import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/playlists/data/m3u_helper.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

void main() {
  group('M3uHelper', () {
    test(
      'matches Windows M3U paths without changing their serialized form',
      () {
        final song = SongModel({
          '_id': 42,
          'title': 'Fixture',
          '_data': r'C:\Music\Fixture\track.mp3',
        });

        expect(
          M3uHelper.matchLibrarySongs(
            [r'D:\Imported\track.mp3'],
            [song],
          ).map((matched) => matched.id),
          [42],
        );
        expect(
          M3uHelper.encode([song]),
          contains(r'C:\Music\Fixture\track.mp3'),
        );
      },
    );

    test('encode uses the requested unknown artist fallback', () {
      final song = SongModel({
        '_id': 1,
        'title': 'Instrumental',
        '_data': '/music/instrumental.mp3',
      });
      expect(
        M3uHelper.encode([song], unknownArtist: 'Noma\'lum san\'atkor'),
        contains('#EXTINF:0,Noma\'lum san\'atkor - Instrumental'),
      );
    });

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

    test(
      'matchLibrarySongs prefers exact path and skips ambiguous filenames',
      () {
        final songA = SongModel({
          '_id': 1,
          'title': 'Song A',
          '_data': '/storage/A/song.mp3',
        });
        final songB = SongModel({
          '_id': 2,
          'title': 'Song B',
          '_data': '/storage/B/song.mp3',
        });
        final uniqueSong = SongModel({
          '_id': 3,
          'title': 'Unique',
          '_data': '/storage/C/unique.mp3',
        });

        final matched = M3uHelper.matchLibrarySongs(
          [
            '/old/path/song.mp3',
            '/storage/A/song.mp3',
            '/other/folder/unique.mp3',
          ],
          [songA, songB, uniqueSong],
        );

        expect(matched.map((s) => s.id).toList(), [1, 3]);
      },
    );
  });
}
