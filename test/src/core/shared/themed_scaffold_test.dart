import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/shared/themed_scaffold.dart';
import 'package:meloplay/src/core/theme/app_theme_data.dart';
import 'package:meloplay/src/core/theme/themes.dart';

void main() {
  testWidgets('ThemedScaffold renders title and body with theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppThemeData.fromTheme(PurpleTheme()),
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
