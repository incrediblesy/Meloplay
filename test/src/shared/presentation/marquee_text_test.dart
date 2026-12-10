import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';

void main() {
  testWidgets(
    'MarqueeText renders plain Text when short and scrolls when overflowing',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(width: 240, child: MarqueeText('Short Title')),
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
    },
  );

  testWidgets(
    'MarqueeText does not throw when text or layout changes mid-scroll',
    (tester) async {
      const sampleText = 'Scrolling Song Title Text';
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 100,
              child: MarqueeText(
                sampleText,
                pauseDuration: Duration(milliseconds: 50),
              ),
            ),
          ),
        ),
      );

      // Advance past pauseDuration and into the scroll animation so offset > 0.5.
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump(const Duration(milliseconds: 300));

      // Transition from overflowing -> fitting (triggers _stopAndReset in LayoutBuilder).
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 600,
              child: MarqueeText(
                sampleText,
                pauseDuration: Duration(milliseconds: 50),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsNothing);
    },
  );
}
