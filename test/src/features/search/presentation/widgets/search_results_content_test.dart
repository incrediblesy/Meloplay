import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/search/bloc/search_bloc.dart';
import 'package:meloplay/src/features/search/data/models/search_result.dart';
import 'package:meloplay/src/features/search/presentation/widgets/search_results_content.dart';

Widget _wrap(Widget child) => MaterialApp(
  localizationsDelegates: const [AppLocalizations.delegate],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: child),
);

SearchResultsContent _content({
  required SearchState state,
  required String query,
  List<String> history = const [],
  SearchFilter filter = SearchFilter.all,
  ValueChanged<String>? onRetry,
  ValueChanged<SearchFilter>? onFilterChanged,
  ValueChanged<String>? onSave,
  VoidCallback? onClearHistory,
  ValueChanged<String>? onRemoveHistory,
  ValueChanged<String>? onSelectHistory,
}) => SearchResultsContent(
  state: state,
  query: query,
  history: history,
  filter: filter,
  scrollController: ScrollController(),
  onResetScroll: () {},
  onFilterChanged: onFilterChanged ?? (_) {},
  onRetryQuery: onRetry ?? (_) {},
  onSaveSearchTerm: onSave ?? (_) {},
  onClearHistory: onClearHistory ?? () {},
  onRemoveHistory: onRemoveHistory ?? (_) {},
  onSelectHistory: onSelectHistory ?? (_) {},
);

void main() {
  testWidgets('renders no-match state for completed empty results', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        _content(
          state: SearchLoaded(
            searchResult: SearchResultModel(
              songs: const [],
              albums: const [],
              artists: const [],
              genres: const [],
            ),
            query: 'missing song',
          ),
          query: 'missing song',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No matches for "missing song"'), findsOneWidget);
  });

  testWidgets('renders idle prompt when query and recent history are empty', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_content(state: SearchInitial(), query: '')));
    await tester.pumpAndSettle();

    expect(find.text('Search your library'), findsOneWidget);
  });
}
