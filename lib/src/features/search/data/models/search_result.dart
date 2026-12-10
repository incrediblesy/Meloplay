import 'package:meloplay/src/shared/media/library/media_library.dart';

class SearchResultModel {
  final List<SongModel> songs;
  final List<ArtistModel> artists;
  final List<AlbumModel> albums;
  final List<GenreModel> genres;

  SearchResultModel({
    required this.songs,
    required this.artists,
    required this.albums,
    required this.genres,
  });
}
