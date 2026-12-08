part of 'search_bloc.dart';

@immutable
sealed class SearchState {}

final class SearchInitial extends SearchState {}

final class SearchLoading extends SearchState {
  SearchLoading({this.query = '', this.previousResult});

  final String query;
  final SearchResultModel? previousResult;
}

final class SearchLoaded extends SearchState {
  final SearchResultModel searchResult;
  final String query;

  SearchLoaded({required this.searchResult, this.query = ''});
}

final class SearchError extends SearchState {
  final String message;
  final String query;

  SearchError({required this.message, this.query = ''});
}
