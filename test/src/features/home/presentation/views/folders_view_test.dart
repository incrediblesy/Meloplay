import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/library/presentation/folders/folders_view.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

SongModel _songWithPath(int id, String path) => SongModel({
  '_id': id,
  'title': 'Song $id',
  '_data': path,
  'duration': 120000,
});

void main() {
  group('groupSongsByFolder', () {
    test('groups songs by parent directory and sorts alphabetically', () {
      final songs = [
        _songWithPath(1, '/storage/emulated/0/Music/Rock/a.mp3'),
        _songWithPath(2, '/storage/emulated/0/Music/Ambient/b.mp3'),
        _songWithPath(3, '/storage/emulated/0/Music/Rock/c.mp3'),
      ];

      final groups = groupSongsByFolder(songs);

      expect(groups.length, 2);
      expect(groups[0].name, 'Ambient');
      expect(groups[0].songs.length, 1);
      expect(groups[1].name, 'Rock');
      expect(groups[1].songs.length, 2);
    });
  });
}
