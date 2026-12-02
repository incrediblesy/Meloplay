import 'dart:async';

import 'package:bloc/bloc.dart';
// ignore: depend_on_referenced_packages
import 'package:meta/meta.dart';

import 'package:meloplay/src/features/search/data/models/search_result.dart';
import 'package:meloplay/src/features/search/data/repositories/search_repository.dart';

part 'search_event.dart';
part 'search_state.dart';

EventTransformer<T> _debounce<T>(Duration duration) {
  return (events, mapper) {
    Timer? timer;
    StreamController<T>? controller;
    StreamSubscription<T>? subscription;

    controller = StreamController<T>(
      onListen: () {
        subscription = events.listen(
          (event) {
            timer?.cancel();
            timer = Timer(duration, () {
              if (controller != null && !controller.isClosed) {
                controller.add(event);
              }
            });
          },
          onError: (Object error, StackTrace stackTrace) {
            controller?.addError(error, stackTrace);
          },
          onDone: () {
            timer?.cancel();
            controller?.close();
          },
        );
      },
      onCancel: () async {
        timer?.cancel();
        await subscription?.cancel();
      },
    );

    return controller.stream.asyncExpand(mapper);
  };
}

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({
    required SearchRepository repository,
    Duration debounceDuration = const Duration(milliseconds: 250),
  }) : super(SearchInitial()) {
    on<SearchQueryChanged>(
      (event, emit) async {
        final query = event.query.trim();
        if (query.isEmpty) {
          emit(SearchInitial());
          return;
        }
        emit(SearchLoading());
        try {
          final result = await repository.search(query);
          emit(SearchLoaded(searchResult: result));
        } catch (e) {
          emit(SearchError(message: 'Search failed: $e'));
        }
      },
      transformer: _debounce(debounceDuration),
    );
  }
}
