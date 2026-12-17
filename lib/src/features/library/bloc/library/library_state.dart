part of 'library_bloc.dart';

@immutable
class LibraryState {
  final bool isLoading;

  final List<SongModel> songs;
  final List<ArtistModel> artists;
  final List<AlbumModel> albums;
  final List<GenreModel> genres;
  final int sortType;
  final int sortOrder;

  final String? error;

  const LibraryState({
    this.isLoading = false,

    this.songs = const [],
    this.artists = const [],
    this.albums = const [],
    this.genres = const [],
    this.sortType = 0,
    this.sortOrder = 0,
    this.error,
  });

  LibraryState copyWith({
    bool? isLoading,
    List<SongModel>? songs,
    List<ArtistModel>? artists,
    List<AlbumModel>? albums,
    List<GenreModel>? genres,
    int? sortType,
    int? sortOrder,
    String? error,
  }) {
    return LibraryState(
      isLoading: isLoading ?? this.isLoading,
      songs: songs ?? this.songs,
      artists: artists ?? this.artists,
      albums: albums ?? this.albums,
      genres: genres ?? this.genres,
      sortType: sortType ?? this.sortType,
      sortOrder: sortOrder ?? this.sortOrder,
      error: error,
    );
  }
}
