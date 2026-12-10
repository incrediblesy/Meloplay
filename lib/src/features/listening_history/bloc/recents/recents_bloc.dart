// recents_bloc.dart
import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

part 'recents_event.dart';
part 'recents_state.dart';

class RecentsBloc extends Bloc<RecentsEvent, RecentsState> {
  final SongRepository _repository;

  RecentsBloc({required this._repository}) : super(RecentsInitial()) {
    on<FetchRecents>(_onFetchRecents);
    on<ClearRecents>(_onClearRecents);
  }

  Future<void> _onFetchRecents(
    FetchRecents event,
    Emitter<RecentsState> emit,
  ) async {
    emit(RecentsLoading());
    try {
      final recentSongs = await _repository.getRecentlyPlayedSongs();
      emit(RecentsLoaded(recentSongs));
    } catch (e) {
      emit(RecentsError(e.toString()));
    }
  }

  Future<void> _onClearRecents(
    ClearRecents event,
    Emitter<RecentsState> emit,
  ) async {
    try {
      await _repository.clearRecentlyPlayed();
      emit(RecentsLoaded(const []));
    } catch (e) {
      emit(RecentsError(e.toString()));
    }
  }
}
