import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/search/bloc/search_bloc.dart';
import 'package:meloplay/src/features/search/data/models/search_result.dart';
import 'package:meloplay/src/features/search/data/repositories/search_repository.dart';

class _FakeSearchRepository implements SearchRepository {
  final List<String> queries = [];
  bool shouldThrow = false;
  final Map<String, Completer<SearchResultModel>> pendingByQuery = {};

  @override
  Future<SearchResultModel> search(String query) async {
    queries.add(query);
    final pending = pendingByQuery[query];
    if (pending != null) {
      return pending.future;
    }
    if (shouldThrow) {
      throw Exception('db error');
    }
    return SearchResultModel(
      songs: const [],
      artists: const [],
      albums: const [],
      genres: const [],
    );
  }
}

void main() {
  group('SearchBloc', () {
    late _FakeSearchRepository repository;
    late SearchBloc bloc;

    setUp(() {
      repository = _FakeSearchRepository();
      bloc = SearchBloc(
        repository: repository,
        debounceDuration: const Duration(milliseconds: 30),
      );
    });

    tearDown(() => bloc.close());

    test('debounces rapid queries and executes only the final query', () async {
      bloc.add(SearchQueryChanged('a'));
      bloc.add(SearchQueryChanged('ab'));
      bloc.add(SearchQueryChanged('abc'));

      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(repository.queries, ['abc']);
      expect(bloc.state, isA<SearchLoaded>());
    });

    test(
      'empty query emits SearchInitial without hitting repository',
      () async {
        bloc.add(SearchQueryChanged('   '));
        await Future<void>.delayed(const Duration(milliseconds: 60));

        expect(repository.queries, isEmpty);
        expect(bloc.state, isA<SearchInitial>());
      },
    );

    test('emits SearchError when repository throws', () async {
      repository.shouldThrow = true;
      bloc.add(SearchQueryChanged('rock'));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(bloc.state, isA<SearchError>());
    });

    test('latest-query-wins suppresses stale delayed responses', () async {
      final slowOld = Completer<SearchResultModel>();
      final fastNew = Completer<SearchResultModel>();
      repository.pendingByQuery['old'] = slowOld;
      repository.pendingByQuery['new'] = fastNew;

      bloc.add(SearchQueryChanged('old'));
      await Future<void>.delayed(const Duration(milliseconds: 45));

      bloc.add(SearchQueryChanged('new'));
      await Future<void>.delayed(const Duration(milliseconds: 45));

      fastNew.complete(
        SearchResultModel(
          songs: const [],
          artists: const [],
          albums: const [],
          genres: const [],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state, isA<SearchLoaded>());
      expect((bloc.state as SearchLoaded).query, 'new');

      // Stale request completes late — must NOT overwrite state with 'old'.
      slowOld.complete(
        SearchResultModel(
          songs: const [],
          artists: const [],
          albums: const [],
          genres: const [],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state, isA<SearchLoaded>());
      expect((bloc.state as SearchLoaded).query, 'new');
    });

    test('clearing query cancels pending search immediately', () async {
      final slow = Completer<SearchResultModel>();
      repository.pendingByQuery['pending'] = slow;

      bloc.add(SearchQueryChanged('pending'));
      await Future<void>.delayed(const Duration(milliseconds: 45));
      expect(bloc.state, isA<SearchLoading>());

      bloc.add(SearchQueryChanged(''));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state, isA<SearchInitial>());

      slow.complete(
        SearchResultModel(
          songs: const [],
          artists: const [],
          albums: const [],
          genres: const [],
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(bloc.state, isA<SearchInitial>());
    });
  });
}
