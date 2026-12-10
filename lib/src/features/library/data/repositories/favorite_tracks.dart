import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Favorite membership and its library projection. Writers hold the shared
/// storage transaction before calling [save].
class FavoriteTracks {
  const FavoriteTracks(this._storage, this._library);

  final AppStorage _storage;
  final MediaLibrary _library;

  List<String> readIds() =>
      (_storage.getNullable<List<dynamic>>(HiveBox.favoriteSongsKey) ??
              const [])
          .map((id) => id.toString())
          .toList();

  Future<void> save(List<String> ids) =>
      _storage.setValue(HiveBox.favoriteSongsKey, ids);

  Future<List<SongModel>> readSongs() async {
    final ids = readIds().toSet();
    if (ids.isEmpty) return [];
    final songs = await _library.querySongs();
    return songs.where((song) => ids.contains(song.id.toString())).toList();
  }
}
