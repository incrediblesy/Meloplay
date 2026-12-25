import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';

part 'library_event.dart';
part 'library_state.dart';

class LibraryBloc extends Bloc<LibraryEvent, LibraryState> {
  final LibraryRepository repository;

  LibraryBloc({required this.repository}) : super(const LibraryState()) {
    /// =========================
    /// GET SONGS
    /// =========================
    on<GetSongsEvent>((event, emit) async {
      final generation = ++_songsGeneration;
      _pending.add(_songsKey);
      emit(state.copyWith(isLoading: true));

      try {
        final songs = await repository.getSongs();
        if (generation != _songsGeneration || emit.isDone) return;
        _pending.remove(_songsKey);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            songs: songs,
            sortType: repository.currentSortType,
            sortOrder: repository.currentOrderType,
            error: null,
          ),
        );
      } catch (e, s) {
        if (generation != _songsGeneration || emit.isDone) return;
        _pending.remove(_songsKey);
        debugPrintStack(label: e.toString(), stackTrace: s);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            error: 'libraryLoadFailed',
          ),
        );
      }
    });

    /// =========================
    /// SORT SONGS
    /// =========================
    on<SortSongsEvent>((event, emit) async {
      final generation = ++_songsGeneration;
      _pending.add(_songsKey);
      emit(state.copyWith(isLoading: true));

      try {
        await repository.sortSongs(event.sortField, event.sortOrder);
        if (generation != _songsGeneration || emit.isDone) return;
        final songs = await repository.getSongs();
        if (generation != _songsGeneration || emit.isDone) return;
        _pending.remove(_songsKey);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            songs: songs,
            sortType: event.sortField,
            sortOrder: event.sortOrder,
            error: null,
          ),
        );
      } catch (e, s) {
        if (generation != _songsGeneration || emit.isDone) return;
        _pending.remove(_songsKey);
        debugPrintStack(label: e.toString(), stackTrace: s);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            error: 'libraryLoadFailed',
          ),
        );
      }
    });

    /// =========================
    /// GET ARTISTS
    /// =========================
    on<GetArtistsEvent>((event, emit) async {
      if (!event.forceRefresh && state.artists.isNotEmpty) return;
      final generation = ++_artistsGeneration;
      _pending.add(_artistsKey);
      emit(state.copyWith(isLoading: true));

      try {
        final artists = await repository.getArtists();
        if (generation != _artistsGeneration || emit.isDone) return;
        _pending.remove(_artistsKey);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            artists: artists,
            error: null,
          ),
        );
      } catch (e, s) {
        if (generation != _artistsGeneration || emit.isDone) return;
        _pending.remove(_artistsKey);
        debugPrintStack(label: e.toString(), stackTrace: s);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            error: 'libraryLoadFailed',
          ),
        );
      }
    });

    /// =========================
    /// GET ALBUMS
    /// =========================
    on<GetAlbumsEvent>((event, emit) async {
      if (!event.forceRefresh && state.albums.isNotEmpty) return;
      final generation = ++_albumsGeneration;
      _pending.add(_albumsKey);
      emit(state.copyWith(isLoading: true));

      try {
        final albums = await repository.getAlbums();
        if (generation != _albumsGeneration || emit.isDone) return;
        _pending.remove(_albumsKey);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            albums: albums,
            error: null,
          ),
        );
      } catch (e, s) {
        if (generation != _albumsGeneration || emit.isDone) return;
        _pending.remove(_albumsKey);
        debugPrintStack(label: e.toString(), stackTrace: s);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            error: 'libraryLoadFailed',
          ),
        );
      }
    });

    /// =========================
    /// GET GENRES
    /// =========================
    on<GetGenresEvent>((event, emit) async {
      if (!event.forceRefresh && state.genres.isNotEmpty) return;
      final generation = ++_genresGeneration;
      _pending.add(_genresKey);
      emit(state.copyWith(isLoading: true));

      try {
        final genres = await repository.getGenres();
        if (generation != _genresGeneration || emit.isDone) return;
        _pending.remove(_genresKey);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            genres: genres,
            error: null,
          ),
        );
      } catch (e, s) {
        if (generation != _genresGeneration || emit.isDone) return;
        _pending.remove(_genresKey);
        debugPrintStack(label: e.toString(), stackTrace: s);
        emit(
          state.copyWith(
            isLoading: _pending.isNotEmpty,
            error: 'libraryLoadFailed',
          ),
        );
      }
    });
  }

  static const String _songsKey = 'songs';
  static const String _albumsKey = 'albums';
  static const String _artistsKey = 'artists';
  static const String _genresKey = 'genres';

  final Set<String> _pending = {};
  int _songsGeneration = 0;
  int _albumsGeneration = 0;
  int _artistsGeneration = 0;
  int _genresGeneration = 0;
}
