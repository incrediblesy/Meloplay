import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';
import 'package:meloplay/src/core/design_system/theme/app_theme_data.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/app_list_tile.dart';
import 'package:meloplay/src/core/design_system/widgets/app_state_views.dart';
import 'package:meloplay/src/core/design_system/widgets/app_surface_card.dart';
import 'package:meloplay/src/core/design_system/widgets/empty_state_view.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sheet_actions.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sort_sheet.dart';

Widget _app({
  required Widget home,
  Brightness brightness = Brightness.light,
  bool amoled = false,
  bool compact = false,
  double textScale = 1,
}) {
  return MaterialApp(
    theme: AppThemeData.build(
      accent: AppAccents.violet,
      brightness: brightness,
      amoledBlack: amoled,
      compactDensity: compact,
    ),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        size: const Size(320, 640),
      ),
      child: child!,
    ),
    home: home,
  );
}

void main() {
  test('canonical typography scale stays compact', () {
    const scale = <double>[
      AppSizing.font10,
      AppSizing.font11,
      AppSizing.font12,
      AppSizing.font13,
      AppSizing.font14,
      AppSizing.font16,
      AppSizing.font18,
      AppSizing.font20,
      AppSizing.font22,
      AppSizing.font24,
      AppSizing.font30,
    ];
    expect(scale.toSet().length, scale.length);
    expect(scale.length, lessThanOrEqualTo(11));
  });

  testWidgets('primary button variants share 48dp interaction heights', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        home: Scaffold(
          body: Column(
            children: [
              FilledButton(onPressed: () {}, child: const Text('Primary')),
              OutlinedButton(onPressed: () {}, child: const Text('Secondary')),
              TextButton(onPressed: () {}, child: const Text('Text')),
              IconButton(onPressed: () {}, icon: const Icon(Icons.close)),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(FilledButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(OutlinedButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(TextButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(IconButton)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('AppMotion collapses to zero when animations are disabled', (
    tester,
  ) async {
    late Duration resolved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            resolved = AppMotion.resolve(context, AppMotion.standard);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(resolved, AppMotion.standard);

    late Duration disabled;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Builder(
          builder: (context) {
            disabled = AppMotion.resolve(context, AppMotion.standard);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(disabled, Duration.zero);
  });

  testWidgets(
    'design-system gallery renders without overflow at 320dp/2x text',
    (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          _app(
            brightness: brightness,
            amoled: brightness == Brightness.dark,
            compact: true,
            textScale: 2,
            home: const Scaffold(
              body: SingleChildScrollView(
                padding: EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppSurfaceCard(
                      selected: true,
                      child: AppListTile(
                        title: 'Very long playlist title that should truncate',
                        subtitle: 'Supporting metadata that wraps to two lines',
                        leading: Icon(Icons.queue_music_rounded),
                        trailing: AppIconButton(
                          icon: Icons.more_vert_rounded,
                          tooltip: 'Options',
                          onPressed: null,
                        ),
                      ),
                    ),
                    SizedBox(height: AppSpacing.md),
                    EmptyStateView(
                      icon: Icons.library_music_outlined,
                      title: 'Nothing here yet',
                      subtitle: 'Add music to see it appear here.',
                    ),
                    SizedBox(height: AppSpacing.md),
                    AppLoadingView(message: 'Loading'),
                    SizedBox(height: AppSpacing.md),
                    AppInlineSpinner(),
                    SizedBox(height: AppSpacing.md),
                    AppErrorState(
                      title: 'Could not load',
                      message: 'Try again',
                      onRetry: _noop,
                      retryLabel: 'Retry',
                    ),
                    SizedBox(height: AppSpacing.md),
                    AppSheetActions(
                      primaryLabel: 'Save',
                      onPrimary: _noop,
                      secondaryLabel: 'Cancel',
                      onSecondary: _noop,
                      stacked: false,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets('shared sort sheet applies selection only after Apply', (
    tester,
  ) async {
    AppSortResult<int>? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showAppSortSheet<int>(
                  context: context,
                  title: 'Sort',
                  current: 0,
                  showOrder: true,
                  options: const [
                    AppSortOption(value: 0, label: 'Title', icon: Icons.title),
                    AppSortOption(
                      value: 1,
                      label: 'Artist',
                      icon: Icons.person,
                    ),
                  ],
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
    expect(result, isNull);
    await tester.tap(find.text('Artist'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(result?.value, 1);
  });
  testWidgets('AppListTile respects compact density while keeping 48dp', (
    tester,
  ) async {
    Future<double> heightFor({required bool compact}) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        _app(
          compact: compact,
          home: Scaffold(
            key: ValueKey(compact),
            body: const AppListTile(title: 'Row', subtitle: 'Subtitle'),
          ),
        ),
      );
      await tester.pump();
      return tester.getSize(find.byType(AppListTile)).height;
    }

    final standard = await heightFor(compact: false);
    final compact = await heightFor(compact: true);
    expect(compact, lessThan(standard));
    expect(compact, greaterThanOrEqualTo(48));
  });
}

void _noop() {}
