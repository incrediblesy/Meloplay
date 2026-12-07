import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/features/home/data/repositories/home_repository.dart';
import 'package:meloplay/src/features/search/data/models/search_result.dart';

class SearchRepository {
  SearchRepository({required MediaLibrary audioQuery, AppStorage? storage})
    : _mediaLibrary = audioQuery,
      _storage = storage;

  final MediaLibrary _mediaLibrary;
  final AppStorage? _storage;

  Future<SearchResultModel> search(String query) async {
    final results = await Future.wait<dynamic>([
      _mediaLibrary.searchSongs(query),
      _mediaLibrary.searchAlbums(query),
      _mediaLibrary.searchArtists(query),
      _mediaLibrary.searchGenres(query),
    ]);

    var songs = results[0] as List<SongModel>;
    var albums = results[1] as List<AlbumModel>;
    var artists = results[2] as List<ArtistModel>;
    var genres = results[3] as List<GenreModel>;

    final storage = _storage;
    if (storage != null && HomeRepository.hasActiveFilters(storage)) {
      songs = HomeRepository.applyFilters(songs, storage);
      final allFiltered = HomeRepository.applyFilters(
        await _mediaLibrary.querySongs(),
        storage,
      );
      final validAlbumIds = <int>{};
      final validArtistIds = <int>{};
      final validGenreIds = <int>{};
      final validGenreNames = <String>{};
      for (final s in allFiltered) {
        if (s.albumId != null) validAlbumIds.add(s.albumId!);
        if (s.artistId != null) validArtistIds.add(s.artistId!);
        if (s.genreId != null) validGenreIds.add(s.genreId!);
        final g = s.genre?.trim().toLowerCase();
        if (g != null && g.isNotEmpty) validGenreNames.add(g);
      }
      albums = albums.where((a) => validAlbumIds.contains(a.id)).toList();
      artists = artists.where((a) => validArtistIds.contains(a.id)).toList();
      genres = genres
          .where(
            (g) =>
                validGenreIds.contains(g.id) ||
                validGenreNames.contains(g.genre.trim().toLowerCase()),
          )
          .toList();
    }

    return SearchResultModel(
      songs: songs,
      albums: albums,
      artists: artists,
      genres: genres,
    );
  }
}
