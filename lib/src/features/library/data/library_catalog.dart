import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Presentation-facing library read contract implemented by LibraryRepository.
abstract interface class LibraryCatalog {
  Future<List<SongModel>> getSongs();
  Future<List<SongModel>> getAllSongsUnfiltered();
  Future<List<SongModel>> getSongsByAlbum(
    int albumId, {
    String? groupKey,
    String? albumName,
  });
  Future<List<SongModel>> getSongsByArtist(int artistId, {String? artistName});
  Future<List<SongModel>> getSongsByGenre(int genreId);
}
