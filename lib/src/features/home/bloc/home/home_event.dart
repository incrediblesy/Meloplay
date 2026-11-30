part of 'home_bloc.dart';

@immutable
sealed class HomeEvent {}

class GetSongsEvent extends HomeEvent {}

class GetArtistsEvent extends HomeEvent {
  final bool forceRefresh;
  GetArtistsEvent({this.forceRefresh = false});
}

class GetAlbumsEvent extends HomeEvent {
  final bool forceRefresh;
  GetAlbumsEvent({this.forceRefresh = false});
}

class GetGenresEvent extends HomeEvent {
  final bool forceRefresh;
  GetGenresEvent({this.forceRefresh = false});
}

class SortSongsEvent extends HomeEvent {
  final int songSortType;
  final int orderType;

  SortSongsEvent(this.songSortType, this.orderType);
}
