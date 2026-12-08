import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _TestTabShell extends StatefulWidget {
  const _TestTabShell();

  @override
  State<_TestTabShell> createState() => _TestTabShellState();
}

class _TestTabShellState extends State<_TestTabShell>
    with SingleTickerProviderStateMixin {
  int _navIndex = 0;
  late final TabController _libraryTabs = TabController(length: 2, vsync: this);

  @override
  void dispose() {
    _libraryTabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _navIndex,
        children: [
          Column(
            children: [
              TabBar(
                controller: _libraryTabs,
                tabs: const [
                  Tab(text: 'Songs'),
                  Tab(text: 'Albums'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  controller: _libraryTabs,
                  children: const [
                    _KeepAliveList(prefix: 'Song'),
                    _KeepAliveList(prefix: 'Album'),
                  ],
                ),
              ),
            ],
          ),
          const Center(child: Text('Settings Tab')),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (i) => setState(() => _navIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.library_music),
            label: 'Library',
          ),
          NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

class _KeepAliveList extends StatefulWidget {
  const _KeepAliveList({required this.prefix});

  final String prefix;

  @override
  State<_KeepAliveList> createState() => _KeepAliveListState();
}

class _KeepAliveListState extends State<_KeepAliveList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView.builder(
      key: PageStorageKey<String>('list_${widget.prefix}'),
      itemCount: 60,
      itemExtent: 56,
      itemBuilder: (_, i) => ListTile(title: Text('${widget.prefix} $i')),
    );
  }
}

void main() {
  testWidgets(
    'IndexedStack + AutomaticKeepAliveClientMixin preserves sub-tab and scroll offset across nav switches',
    (tester) async {
      await tester.pumpWidget(const MaterialApp(home: _TestTabShell()));
      await tester.pumpAndSettle();

      // Switch to Albums sub-tab and scroll down.
      await tester.tap(find.text('Albums'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.text('Album 0'), findsNothing);

      // Switch bottom navigation to Settings and back to Library.
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Settings Tab'), findsOneWidget);

      await tester.tap(find.text('Library'));
      await tester.pumpAndSettle();

      // Albums sub-tab is still active and scroll position is preserved.
      expect(find.text('Album 0'), findsNothing);
      expect(find.text('Album 12'), findsOneWidget);
    },
  );
}
