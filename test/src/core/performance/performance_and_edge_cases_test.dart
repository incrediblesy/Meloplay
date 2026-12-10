import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/playlists/data/m3u_helper.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/features/library/presentation/folders/folders_view.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

import '../../../helpers/fake_storage.dart';

class _LargeLibraryAudioQuery implements MediaLibrary {
  _LargeLibraryAudioQuery(this.songs);
  final List<SongModel> songs;

  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async => songs;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _NoOpPlaylistDB implements PlaylistDB {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Performance & stress tests', () {
    test('groupSongsByFolder groups 10,000 songs across 200 folders within budget', () {
      final songs = List<SongModel>.generate(10000, (i) {
        final folderIdx = i % 200;
        final sep = i.isEven ? '/' : r'\';
        return SongModel({
          '_id': i + 1,
          'title': 'Song $i',
          '_data':
              '${sep}storage${sep}Music${sep}Folder_$folderIdx${sep}track_$i.mp3',
        });
      });

      final sw = Stopwatch()..start();
      final groups = groupSongsByFolder(songs);
      sw.stop();

      expect(groups.length, 200);
      expect(groups.fold<int>(0, (sum, g) => sum + g.songs.length), 10000);
      expect(sw.elapsedMilliseconds, lessThan(1000));
    });

    test(
      'LrcParser handles 2,000-line multi-timestamp LRC quickly and accurately',
      () {
        final buffer = StringBuffer();
        for (var i = 1999; i >= 0; i--) {
          final min = (i ~/ 60).toString().padLeft(2, '0');
          final sec = (i % 60).toString().padLeft(2, '0');
          buffer.writeln('[$min:$sec.50] Line $i');
        }
        buffer.writeln('[invalid] should be ignored');
        buffer.writeln('');

        final sw = Stopwatch()..start();
        final lines = LrcParser.parse(buffer.toString());
        final idxStart = LrcParser.activeLineIndex(lines, Duration.zero);
        final idxMid = LrcParser.activeLineIndex(
          lines,
          const Duration(minutes: 16, seconds: 40, milliseconds: 500),
        );
        final idxEnd = LrcParser.activeLineIndex(
          lines,
          const Duration(hours: 2),
        );
        sw.stop();

        expect(lines.length, 2000);
        expect(lines.first.text, 'Line 0');
        expect(lines.last.text, 'Line 1999');
        expect(idxStart, -1);
        expect(idxMid, 1000);
        expect(idxEnd, 1999);
        expect(sw.elapsedMilliseconds, lessThan(500));
      },
    );

    test('M3uHelper encodes and parses 5,000 tracks within budget', () {
      final songs = List<SongModel>.generate(
        5000,
        (i) => SongModel({
          '_id': i + 1,
          'title': 'Track $i',
          'artist': 'Artist ${i % 50}',
          'duration': 210000,
          '_data': '/storage/emulated/0/Music/track_$i.mp3',
        }),
      );

      final sw = Stopwatch()..start();
      final encoded = M3uHelper.encode(songs);
      final parsed = M3uHelper.parsePaths(encoded);
      sw.stop();

      expect(parsed.length, 5000);
      expect(parsed.first, '/storage/emulated/0/Music/track_0.mp3');
      expect(parsed.last, '/storage/emulated/0/Music/track_4999.mp3');
      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    test('SongRepository.getMostPlayedSongs sorts 5,000-song library and respects limit 50', () async {
      final songs = List<SongModel>.generate(
        5000,
        (i) => SongModel({
          '_id': i + 1,
          'title': 'Song ${i + 1}',
          '_data': '/music/${i + 1}.mp3',
          'duration': 180000,
        }),
      );
      final storage = FakeAppStorage();
      final counts = <String, int>{
        for (var i = 1; i <= 500; i++) i.toString(): i,
      };
      await storage.setValue('playCounts', counts);

      final repo = SongRepository(
        storage: storage,
        audioQuery: _LargeLibraryAudioQuery(songs),
        playlistDb: _NoOpPlaylistDB(),
      );

      final sw = Stopwatch()..start();
      final top = await repo.getMostPlayedSongs(limit: 50);
      sw.stop();

      expect(top.length, 50);
      expect(top.first.id, 500);
      expect(top.last.id, 451);
      expect(sw.elapsedMilliseconds, lessThan(500));
    });

    test(
      'SmartPlaylistEvaluator filters and sorts 10,000 tracks within budget',
      () {
        final songs = List<SongModel>.generate(
          10000,
          (i) => SongModel({
            '_id': i + 1,
            'title': 'Track $i',
            'artist': 'Artist ${i % 50}',
            'genre': i.isEven ? 'Electronic' : 'Rock',
            'duration': 120000 + (i % 120) * 1000,
            '_data': '/music/${i % 100}/track_$i.mp3',
          }),
        );
        const def = SmartPlaylistDefinition(
          matchMode: SmartRuleMatchMode.all,
          rules: [
            SmartPlaylistRule(
              field: SmartRuleField.genre,
              operator: SmartRuleOperator.equals,
              value: 'electronic',
            ),
            SmartPlaylistRule(
              field: SmartRuleField.durationMs,
              operator: SmartRuleOperator.greaterThan,
              value: '180000',
            ),
          ],
          sortBy: SmartSortBy.playCountDesc,
          limit: 100,
        );
        final counts = <String, int>{
          for (var i = 1; i <= 10000; i += 2) i.toString(): i % 25,
        };

        final sw = Stopwatch()..start();
        final result = SmartPlaylistEvaluator.evaluate(
          def,
          songs,
          favoriteIds: const {},
          playCounts: counts,
        );
        sw.stop();

        expect(result.length, 100);
        expect(sw.elapsedMilliseconds, lessThan(500));
      },
    );
  });
}
