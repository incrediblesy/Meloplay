import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';

void main() {
  testWidgets('MarqueeText renders plain Text when short and scrolls when overflowing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 240,
            child: MarqueeText('Short Title'),
          ),
        ),
      ),
    );
    expect(find.text('Short Title'), findsOneWidget);
    expect(find.byType(SingleChildScrollView), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 120,
            child: MarqueeText(
              'A Very Long Song Or Album Title That Exceeds The Available Width',
            ),
          ),
        ),
      ),
    );
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.byType(ShaderMask), findsOneWidget);
  });
}
