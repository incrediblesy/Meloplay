import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/presentation/layout/primary_tab_header.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/features/search/bloc/search_bloc.dart';
import 'package:meloplay/src/features/search/presentation/widgets/search_results_content.dart';

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    this.embedded = false,
    this.storage,
    this.scrollController,
    this.onOpenSettings,
  });

  final bool embedded;
  final AppStorage? storage;
  final ScrollController? scrollController;
  final VoidCallback? onOpenSettings;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  ScrollController? _ownedScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ??
      (_ownedScrollController ??= ScrollController());
  late List<String> _history;
  SearchFilter _filter = SearchFilter.all;

  AppStorage get _storage => widget.storage ?? sl<AppStorage>();

  @override
  void initState() {
    super.initState();
    _history = List<String>.from(
      _storage.getValue<List<dynamic>>(
        HiveBox.searchHistoryKey,
        defaultValue: const <dynamic>[],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _ownedScrollController?.dispose();
    super.dispose();
  }

  void _resetScroll() {
    if (_scrollController.hasClients && _scrollController.offset > 0) {
      _scrollController.jumpTo(0);
    }
  }

  void _onQueryChanged(String value) {
    setState(() {
      if (value.trim().isEmpty) {
        _filter = SearchFilter.all;
      }
    });
    context.read<SearchBloc>().add(SearchQueryChanged(value.trim()));
  }

  void _removeHistoryTerm(String term) {
    _history.remove(term);
    _storage.setValue(HiveBox.searchHistoryKey, _history);
    setState(() {});
  }

  void _saveSearchTerm(String term) {
    final trimmed = term.trim();
    if (trimmed.isEmpty) return;
    _history.remove(trimmed);
    _history.insert(0, trimmed);
    if (_history.length > 10) {
      _history = _history.sublist(0, 10);
    }
    _storage.setValue(HiveBox.searchHistoryKey, _history);
    setState(() {});
  }

  void _clearHistory() {
    _history.clear();
    _storage.setValue(HiveBox.searchHistoryKey, const <String>[]);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.embedded)
          PrimaryTabHeader(
            title: l10n.tr('search'),
            onOpenSettings: widget.onOpenSettings,
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, widget.embedded ? 0 : 6, 16, 8),
          child: _buildSearchField(context),
        ),
        Expanded(child: _buildResults()),
      ],
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(l10n.tr('search')),
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: ThemeColors.gradient(context)),
        child: Material(type: MaterialType.transparency, child: content),
      ),
    );
  }

  Widget _buildSearchField(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TextField(
      controller: _controller,
      onChanged: _onQueryChanged,
      onSubmitted: (term) {
        _saveSearchTerm(term);
        FocusScope.of(context).unfocus();
      },
      textInputAction: TextInputAction.search,
      style: TextStyle(color: colorScheme.onSurface, fontSize: 14),
      decoration: InputDecoration(
        isDense: true,
        hintText: AppLocalizations.of(context).tr('searchHint'),
        hintStyle: TextStyle(
          color: colorScheme.onSurface.withValues(alpha: 0.5),
          fontSize: 14,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: colorScheme.onSurface.withValues(alpha: 0.65),
        ),
        suffixIcon: _controller.text.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _controller.clear();
                  _onQueryChanged('');
                },
                tooltip: AppLocalizations.of(context).tr('clear'),
                icon: const Icon(Icons.close_rounded, size: 18),
              )
            : null,
        filled: true,
        fillColor: isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
      ),
    );
  }

  Widget _buildResults() => BlocBuilder<SearchBloc, SearchState>(
    builder: (context, state) => SearchResultsContent(
      state: state,
      query: _controller.text,
      history: _history,
      filter: _filter,
      scrollController: _scrollController,
      onResetScroll: _resetScroll,
      onFilterChanged: (filter) => setState(() => _filter = filter),
      onRetryQuery: _onQueryChanged,
      onSaveSearchTerm: _saveSearchTerm,
      onClearHistory: _clearHistory,
      onRemoveHistory: _removeHistoryTerm,
      onSelectHistory: (term) {
        _controller.value = TextEditingValue(
          text: term,
          selection: TextSelection.collapsed(offset: term.length),
        );
        _onQueryChanged(term);
      },
    ),
  );
}
