import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/app_theme_data.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/app_list_tile.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';
import 'package:meloplay/src/core/design_system/widgets/app_surface_card.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sheet_actions.dart';

Widget _gallery({required Brightness brightness}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppThemeData.build(
      accent: AppAccents.violet,
      brightness: brightness,
      amoledBlack: brightness == Brightness.dark,
    ),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.noScaling,
        disableAnimations: true,
        size: const Size(400, 900),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSurfaceCard(
              selected: true,
              child: AppListTile(
                title: 'Selected playlist',
                subtitle: '12 songs',
                leading: const Icon(Icons.queue_music_rounded),
                trailing: AppIconButton(
                  icon: Icons.more_vert_rounded,
                  tooltip: 'Options',
                  onPressed: () {},
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.smMd),
            const AppSurfaceCard(
              child: AppListTile(
                title: 'Recent album',
                subtitle: 'Artist name',
                leading: Icon(Icons.album_outlined),
              ),
            ),
            const SizedBox(height: AppSpacing.smMd),
            const Row(
              children: [
                Expanded(
                  child: FilledButton(onPressed: _noop, child: Text('Primary')),
                ),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _noop,
                    child: Text('Secondary'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.smMd),
            const AppSheetActions(
              stacked: false,
              secondaryLabel: 'Cancel',
              onSecondary: _noop,
              primaryLabel: 'Apply',
              onPrimary: _noop,
            ),
            const SizedBox(height: AppSpacing.smMd),
            const AppLoadingView(message: 'Loading library'),
            const SizedBox(height: AppSpacing.smMd),
            const AppInlineSpinner(),
            const SizedBox(height: AppSpacing.smMd),
            const AppErrorState(
              title: 'Could not load',
              message: 'Check storage and try again.',
              onRetry: _noop,
              retryLabel: 'Retry',
            ),
          ],
        ),
      ),
    ),
  );
}

void _noop() {}

void main() {
  late GoldenFileComparator previousComparator;

  setUp(() {
    previousComparator = goldenFileComparator;
    goldenFileComparator = _TolerantGoldenComparator(
      Uri.parse('test/src/core/design_system/design_system_golden_test.dart'),
      precisionTolerance: 0.02,
    );
  });

  tearDown(() {
    goldenFileComparator = previousComparator;
  });

  testWidgets('design system gallery matches light golden', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_gallery(brightness: Brightness.light));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/design_system_light.png'),
    );
  });

  testWidgets('design system gallery matches dark golden', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_gallery(brightness: Brightness.dark));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/design_system_dark.png'),
    );
  });
}

class _TolerantGoldenComparator extends LocalFileComparator {
  _TolerantGoldenComparator(super.testFile, {required this.precisionTolerance});

  final double precisionTolerance;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    final passed = result.passed || result.diffPercent <= precisionTolerance;
    if (passed) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}
