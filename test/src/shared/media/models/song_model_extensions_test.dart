import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

SongModel _track({
  required int id,
  required String title,
  int? track,
  String? discNumber,
}) => SongModel({
  '_id': id,
  'title': title,
  'track': track,
  'disc_number': discNumber,
});

void main() {
  group('Album disc & track sorting', () {
    test(
      'parses discNumber strings ("2/3") and MediaStore track encoding (2001)',
      () {
        expect(
          _track(
            id: 1,
            title: 'A',
            discNumber: '2/3',
            track: 1,
          ).explicitDiscNumber,
          2,
        );
        expect(_track(id: 2, title: 'B', track: 2005).explicitDiscNumber, 2);
        expect(_track(id: 2, title: 'B', track: 2005).resolvedTrackNumber, 5);
        expect(_track(id: 3, title: 'C', track: 4).explicitDiscNumber, isNull);
        expect(_track(id: 3, title: 'C', track: 4).resolvedDiscNumber, 1);
      },
    );

    test('normalizes mixed disc tags so untagged tracks sort with Disc 1, not before Disc 1', () {
      final songs = [
        _track(id: 1, title: 'Disc 2 Track 1', track: 2001),
        _track(id: 2, title: 'Untagged Track 3', track: 3),
        _track(id: 3, title: 'Disc 1 Track 2', track: 1002),
        _track(id: 4, title: 'No Track Tag', track: 0),
        _track(id: 5, title: 'Disc 1 Track 1', track: 1001),
        _track(
          id: 6,
          title: 'Disc 2 via disc_number',
          discNumber: '2/2',
          track: 2,
        ),
      ];

      final sorted = sortAlbumTracks(songs);
      expect(sorted.map((s) => s.id).toList(), [
        5, // Disc 1, Track 1
        3, // Disc 1, Track 2
        2, // Normalized Disc 1, Track 3
        4, // Normalized Disc 1, untagged (after tagged)
        1, // Disc 2, Track 1
        6, // Disc 2, Track 2
      ]);
    });
  });
}
