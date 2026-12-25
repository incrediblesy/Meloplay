import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Ordered recent-track history. Writers hold the shared storage transaction.
class RecentTracks {
  const RecentTracks(this._storage, this._library);

  static const maxEntries = 50;

  final AppStorage _storage;
  final MediaLibrary _library;

  List<String> readIds() {
    final seen = <String>{};
    final ids = <String>[];
    for (final raw
        in _storage.getNullable<List<dynamic>>(
              HiveBox.recentlyPlayedSongsKey,
            ) ??
            const <dynamic>[]) {
      final id = raw.toString();
      if (seen.add(id)) ids.add(id);
    }
    return ids;
  }

  Future<void> save(List<String> ids) =>
      _storage.setValue(HiveBox.recentlyPlayedSongsKey, ids);

  Future<void> record(String id) {
    final ids = readIds()
      ..removeWhere((existing) => existing == id)
      ..insert(0, id);
    if (ids.length > maxEntries) ids.removeRange(maxEntries, ids.length);
    return save(ids);
  }

  Future<List<SongModel>> readSongs() async {
    final ids = readIds();
    if (ids.isEmpty) return [];
    final ranks = <String, int>{};
    for (final (index, id) in ids.indexed) {
      ranks.putIfAbsent(id, () => index);
    }
    int? rank(SongModel song) => ranks[song.id.toString()];
    final songs = await _library.querySongs();
    return songs.where((song) => rank(song) != null).toList()
      ..sort((first, second) => rank(first)!.compareTo(rank(second)!));
  }
}
