import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/home/bloc/search/search_bloc.dart';
import 'package:meloplay/src/features/home/data/models/search_result.dart';
import 'package:meloplay/src/features/home/data/repositories/search_repository.dart';

class _FakeSearchRepository implements SearchRepository {
  final List<String> queries = [];
  bool shouldThrow = false;

  @override
  Future<SearchResultModel> search(String query) async {
    queries.add(query);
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

    test('empty query emits SearchInitial without hitting repository', () async {
      bloc.add(SearchQueryChanged('   '));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(repository.queries, isEmpty);
      expect(bloc.state, isA<SearchInitial>());
    });

    test('emits SearchError when repository throws', () async {
      repository.shouldThrow = true;
      bloc.add(SearchQueryChanged('rock'));
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(bloc.state, isA<SearchError>());
    });
  });
}
