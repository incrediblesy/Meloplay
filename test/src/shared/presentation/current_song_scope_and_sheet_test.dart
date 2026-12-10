import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/shared/presentation/player/current_song_scope.dart';

class _TrackingRow extends StatelessWidget {
  const _TrackingRow({required this.songId, required this.onBuild});

  final String songId;
  final VoidCallback onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    final isCurrent = CurrentSongScope.maybeIsCurrent(context, songId) ?? false;
    return Text('$songId:$isCurrent');
  }
}

void main() {
  group('CurrentSongScope', () {
    testWidgets(
      'rebuilds ONLY the previously playing and newly playing rows on track change',
      (tester) async {
        final builds = <String, int>{'1': 0, '2': 0, '3': 0};
        final currentId = ValueNotifier<String?>('1');
        addTearDown(currentId.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: ValueListenableBuilder<String?>(
              valueListenable: currentId,
              builder: (_, id, child) =>
                  CurrentSongScope(currentSongId: id, child: child!),
              child: Column(
                children: [
                  _TrackingRow(
                    songId: '1',
                    onBuild: () => builds['1'] = builds['1']! + 1,
                  ),
                  _TrackingRow(
                    songId: '2',
                    onBuild: () => builds['2'] = builds['2']! + 1,
                  ),
                  _TrackingRow(
                    songId: '3',
                    onBuild: () => builds['3'] = builds['3']! + 1,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(builds, {'1': 1, '2': 1, '3': 1});
        expect(find.text('1:true'), findsOneWidget);
        expect(find.text('2:false'), findsOneWidget);
        expect(find.text('3:false'), findsOneWidget);

        // Switch from track 1 -> track 2; track 3 must NOT rebuild!
        currentId.value = '2';
        await tester.pump();

        expect(builds['1'], 2);
        expect(builds['2'], 2);
        expect(builds['3'], 1);
        expect(find.text('1:false'), findsOneWidget);
        expect(find.text('2:true'), findsOneWidget);
      },
    );
  });

  group('showAppBottomSheet landscape overflow safety', () {
    testWidgets(
      'renders tall action sheet on short 800x360 landscape viewport without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(800, 360);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () {
                    showAppBottomSheet<void>(
                      context: context,
                      title: 'Very Long Track Name For Landscape Testing',
                      subtitle: 'Artist Name',
                      builder: (_) => Column(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(
                          10,
                          (i) =>
                              ListTile(dense: true, title: Text('Action $i')),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Action 0'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
