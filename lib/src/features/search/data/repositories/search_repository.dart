import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/features/search/data/models/search_result.dart';

class SearchRepository {
  SearchRepository({required MediaLibrary audioQuery})
    : _mediaLibrary = audioQuery;

  final MediaLibrary _mediaLibrary;

  Future<SearchResultModel> search(String query) async {
    final results = await Future.wait<dynamic>([
      _mediaLibrary.searchSongs(query),
      _mediaLibrary.searchAlbums(query),
      _mediaLibrary.searchArtists(query),
      _mediaLibrary.searchGenres(query),
    ]);

    return SearchResultModel(
      songs: results[0] as List<SongModel>,
      albums: results[1] as List<AlbumModel>,
      artists: results[2] as List<ArtistModel>,
      genres: results[3] as List<GenreModel>,
    );
  }
}
