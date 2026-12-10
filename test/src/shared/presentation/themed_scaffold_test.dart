import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/design_system/widgets/themed_scaffold.dart';
import 'package:meloplay/src/core/design_system/theme/app_accent.dart';
import 'package:meloplay/src/core/design_system/theme/app_theme_data.dart';

void main() {
  testWidgets('ThemedScaffold renders title and body with theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.build(
          accent: AppAccents.violet,
          brightness: Brightness.dark,
        ),
        home: const ThemedScaffold(
          title: 'Test Screen',
          body: Center(child: Text('Hello Meloplay')),
        ),
      ),
    );

    expect(find.text('Test Screen'), findsOneWidget);
    expect(find.text('Hello Meloplay'), findsOneWidget);
  });
}
