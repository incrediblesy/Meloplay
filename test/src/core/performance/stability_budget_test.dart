import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/shared/media/library/album_grouper.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

List<SongModel> _largeLibrary(int count) => [
  for (var i = 0; i < count; i++)
    SongModel({
      '_id': i + 1,
      'title': 'Track ${i % 97}',
      'artist': 'Artist ${i % 173}',
      'album': 'Album ${i % 61}',
      'albumId': i % 61,
      'artistId': i % 173,
      'duration': 180000,
      '_data': '/storage/emulated/0/Music/album_${i % 61}/track_$i.mp3',
    }),
];

void main() {
  test('album grouping stays bounded for a 10k-song library', () {
    final songs = _largeLibrary(10000);
    final stopwatch = Stopwatch()..start();
    final grouped = AlbumGrouper.group(songs);
    stopwatch.stop();
    expect(grouped, isNotEmpty);
    expect(grouped.expand((g) => g.songs).length, 10000);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('smart playlist evaluation stays bounded for a 10k-song library', () {
    final songs = _largeLibrary(10000);
    const definition = SmartPlaylistDefinition(
      matchMode: SmartRuleMatchMode.all,
      rules: [
        SmartPlaylistRule(
          field: SmartRuleField.title,
          operator: SmartRuleOperator.contains,
          value: 'Track 1',
        ),
      ],
      sortBy: SmartSortBy.title,
    );
    final stopwatch = Stopwatch()..start();
    final result = SmartPlaylistEvaluator.evaluate(
      definition,
      songs,
      favoriteIds: const {},
      playCounts: const {},
    );
    stopwatch.stop();
    expect(result, isNotEmpty);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
