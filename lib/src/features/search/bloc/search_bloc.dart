import 'dart:async';

import 'package:bloc/bloc.dart';
// ignore: depend_on_referenced_packages
import 'package:meta/meta.dart';

import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/features/search/data/models/search_result.dart';
import 'package:meloplay/src/features/search/data/repositories/search_repository.dart';

part 'search_event.dart';
part 'search_state.dart';

/// Debounces non-empty queries while cancelling any in-flight search whenever a
/// newer query arrives (latest-query-wins). Empty queries bypass debounce and
/// cancel pending work immediately.
EventTransformer<SearchQueryChanged> _debounceRestartable(Duration duration) {
  return (events, mapper) {
    Timer? timer;
    StreamController<SearchQueryChanged>? controller;
    StreamSubscription<SearchQueryChanged>? subscription;

    controller = StreamController<SearchQueryChanged>(
      onListen: () {
        subscription = events.listen(
          (event) {
            timer?.cancel();
            if (event.query.trim().isEmpty) {
              if (controller != null && !controller.isClosed) {
                controller.add(event);
              }
              return;
            }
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
        if (controller != null && !controller.isClosed) {
          await controller.close();
        }
      },
    );

    // Switch-map semantics: cancel previous mapper subscription on new event.
    return Stream<SearchQueryChanged>.multi((multi) {
      StreamSubscription<SearchQueryChanged>? activeInner;
      StreamSubscription<SearchQueryChanged>? outer;
      outer = controller!.stream.listen(
        (event) {
          unawaited(activeInner?.cancel());
          activeInner = mapper(event)
              .listen(multi.add, onError: multi.addError);
        },
        onError: multi.addError,
        onDone: () async {
          await activeInner?.cancel();
          await multi.close();
        },
      );
      multi.onCancel = () async {
        await activeInner?.cancel();
        await outer?.cancel();
      };
    });
  };
}

class SearchBloc extends Bloc<SearchEvent, SearchState> {
  SearchBloc({
    required SearchRepository repository,
    Duration debounceDuration = const Duration(milliseconds: 250),
  }) : super(SearchInitial()) {
    on<SearchQueryChanged>((event, emit) async {
      final generation = ++_generation;
      final query = event.query.trim();
      if (query.isEmpty) {
        emit(SearchInitial());
        return;
      }
      final prev = switch (state) {
        SearchLoaded(:final searchResult) => searchResult,
        SearchLoading(:final previousResult) => previousResult,
        _ => null,
      };
      emit(SearchLoading(query: query, previousResult: prev));
      try {
        final result = await repository.search(query);
        if (generation != _generation || emit.isDone) return;
        emit(SearchLoaded(searchResult: result, query: query));
      } catch (error, stack) {
        if (generation != _generation || emit.isDone) return;
        unawaited(
          ErrorLogger.instance.recordError(
            error,
            stack,
            context: 'LibrarySearch',
          ),
        );
        emit(SearchError(query: query));
      }
    }, transformer: _debounceRestartable(debounceDuration));
  }

  int _generation = 0;
}
