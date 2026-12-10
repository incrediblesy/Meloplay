part of 'library_bloc.dart';

@immutable
sealed class LibraryEvent {}

class GetSongsEvent extends LibraryEvent {}

class GetArtistsEvent extends LibraryEvent {
  final bool forceRefresh;
  GetArtistsEvent({this.forceRefresh = false});
}

class GetAlbumsEvent extends LibraryEvent {
  final bool forceRefresh;
  GetAlbumsEvent({this.forceRefresh = false});
}

class GetGenresEvent extends LibraryEvent {
  final bool forceRefresh;
  GetGenresEvent({this.forceRefresh = false});
}

class SortSongsEvent extends LibraryEvent {
  final int sortField;
  final int sortOrder;

  SortSongsEvent(this.sortField, this.sortOrder);
}
