import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/library/media_library_index.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/library/data/library_filter_policy.dart';
import 'package:meloplay/src/features/search/data/models/search_result.dart';

class SearchRepository {
  SearchRepository({
    required MediaLibrary audioQuery,
    AppStorage? storage,
    MediaLibraryIndex? libraryIndex,
  }) : _mediaLibrary = audioQuery,
       _storage = storage,
       _libraryIndex = libraryIndex;

  final MediaLibrary _mediaLibrary;
  final AppStorage? _storage;
  final MediaLibraryIndex? _libraryIndex;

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

    final lowerQuery = query.trim().toLowerCase();
    if (_libraryIndex != null && lowerQuery.isNotEmpty) {
      final snapshot = await _libraryIndex.getSnapshot();
      if (snapshot.groupedAlbums.isNotEmpty) {
        albums = snapshot.groupedAlbums
            .where(
              (g) =>
                  g.album.album.toLowerCase().contains(lowerQuery) ||
                  (g.album.artist ?? '').toLowerCase().contains(lowerQuery),
            )
            .map((g) => g.album)
            .toList();
      }
    }

    final storage = _storage;
    if (storage != null && LibraryFilterPolicy.hasActiveFilters(storage)) {
      songs = LibraryFilterPolicy.apply(songs, storage);
      if (_libraryIndex != null) {
        final snapshot = await _libraryIndex.getSnapshot();
        if (snapshot.groupedAlbums.isEmpty) {
          albums = const [];
        }
        artists = artists
            .where((a) => snapshot.filteredByArtistId.containsKey(a.id))
            .toList();
        genres = genres
            .where(
              (g) =>
                  snapshot.filteredByGenreId.containsKey(g.id) ||
                  snapshot.filteredGenreNamesLower.contains(
                    g.genre.trim().toLowerCase(),
                  ),
            )
            .toList();
      } else {
        final allFiltered = LibraryFilterPolicy.apply(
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
    }

    return SearchResultModel(
      songs: songs,
      albums: albums,
      artists: artists,
      genres: genres,
    );
  }
}
