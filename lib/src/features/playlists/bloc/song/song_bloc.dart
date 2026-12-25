// song_bloc.dart
import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

part 'song_event.dart';
part 'song_state.dart';

class SongBloc extends Bloc<SongEvent, SongState> {
  final SongRepository _repository;

  SongBloc({required this._repository}) : super(SongInitial()) {
    on<ToggleFavorite>(_onToggleFavorite);
    on<AddToRecentlyPlayed>(_onAddToRecentlyPlayed);
    on<DeleteSong>(_onDeleteSong);
  }

  bool isFavorite(String songId) => _repository.isFavorite(songId);

  Future<bool> deleteSong(SongModel song) => _repository.deleteSong(song);

  Stream<Set<String>> get favoritesStream => _repository.favoritesStream;

  Future<void> _onDeleteSong(DeleteSong event, Emitter<SongState> emit) async {
    emit(DeleteSongInProgress());
    try {
      final deleted = await _repository.deleteSong(event.song);
      if (deleted) {
        emit(DeleteSongSuccess());
      } else {
        emit(DeleteSongFailure('Deletion cancelled'));
      }
    } catch (e) {
      emit(DeleteSongFailure(e.toString()));
    }
  }

  Future<void> _onToggleFavorite(
    ToggleFavorite event,
    Emitter<SongState> emit,
  ) async {
    emit(ToggleFavoriteInProgress());
    try {
      await _repository.toggleFavorite(event.songId);
      emit(ToggleFavoriteSuccess());
    } catch (e) {
      emit(ToggleFavoriteFailure());
    }
  }

  Future<void> _onAddToRecentlyPlayed(
    AddToRecentlyPlayed event,
    Emitter<SongState> emit,
  ) async {
    emit(AddToRecentlyPlayedInProgress());
    try {
      await _repository.addToRecentlyPlayed(event.songId);
      emit(AddToRecentlyPlayedSuccess());
    } catch (e) {
      emit(AddToRecentlyPlayedError());
    }
  }
}
