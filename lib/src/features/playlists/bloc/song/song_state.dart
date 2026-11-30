part of 'song_bloc.dart';

@immutable
sealed class SongState {}

final class SongInitial extends SongState {}

// toggle favorite
final class ToggleFavoriteInProgress extends SongState {}

final class ToggleFavoriteSuccess extends SongState {}

final class ToggleFavoriteFailure extends SongState {}

// add to recently played
final class AddToRecentlyPlayedInProgress extends SongState {}

final class AddToRecentlyPlayedSuccess extends SongState {}

final class AddToRecentlyPlayedError extends SongState {}

final class DeleteSongInProgress extends SongState {}

final class DeleteSongSuccess extends SongState {}

final class DeleteSongFailure extends SongState {
  final String message;

  DeleteSongFailure(this.message);
}
