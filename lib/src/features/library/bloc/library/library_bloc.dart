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
      // Prevent unnecessary reload
      // if (state.songs.isNotEmpty) return;

      emit(state.copyWith(isLoading: true));

      try {
        final songs = await repository.getSongs();

        emit(
          state.copyWith(
            isLoading: false,
            songs: songs,
            sortType: repository.currentSortType,
            sortOrder: repository.currentOrderType,
          ),
        );
      } catch (e, s) {
        debugPrintStack(label: e.toString(), stackTrace: s);

        emit(state.copyWith(isLoading: false, error: 'libraryLoadFailed'));
      }
    });

    /// =========================
    /// SORT SONGS
    /// =========================
    on<SortSongsEvent>((event, emit) async {
      emit(state.copyWith(isLoading: true));

      try {
        await repository.sortSongs(event.sortField, event.sortOrder);
        final songs = await repository.getSongs();

        emit(
          state.copyWith(
            isLoading: false,
            songs: songs,
            sortType: event.sortField,
            sortOrder: event.sortOrder,
          ),
        );
      } catch (e, s) {
        debugPrintStack(label: e.toString(), stackTrace: s);

        emit(state.copyWith(isLoading: false, error: 'libraryLoadFailed'));
      }
    });

    /// =========================
    /// GET ARTISTS
    /// =========================
    on<GetArtistsEvent>((event, emit) async {
      if (!event.forceRefresh && state.artists.isNotEmpty) return;

      emit(state.copyWith(isLoading: true));

      try {
        final artists = await repository.getArtists();

        emit(state.copyWith(isLoading: false, artists: artists));
      } catch (e, s) {
        debugPrintStack(label: e.toString(), stackTrace: s);

        emit(state.copyWith(isLoading: false, error: 'libraryLoadFailed'));
      }
    });

    /// =========================
    /// GET ALBUMS
    /// =========================
    on<GetAlbumsEvent>((event, emit) async {
      if (!event.forceRefresh && state.albums.isNotEmpty) return;

      emit(state.copyWith(isLoading: true));

      try {
        final albums = await repository.getAlbums();

        emit(state.copyWith(isLoading: false, albums: albums));
      } catch (e, s) {
        debugPrintStack(label: e.toString(), stackTrace: s);

        emit(state.copyWith(isLoading: false, error: 'libraryLoadFailed'));
      }
    });

    /// =========================
    /// GET GENRES
    /// =========================
    on<GetGenresEvent>((event, emit) async {
      if (!event.forceRefresh && state.genres.isNotEmpty) return;

      emit(state.copyWith(isLoading: true));

      try {
        final genres = await repository.getGenres();

        emit(state.copyWith(isLoading: false, genres: genres));
      } catch (e, s) {
        debugPrintStack(label: e.toString(), stackTrace: s);

        emit(state.copyWith(isLoading: false, error: 'libraryLoadFailed'));
      }
    });
  }
}
