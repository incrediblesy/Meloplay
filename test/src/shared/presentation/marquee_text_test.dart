import 'dart:async';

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
      expect(find.byType(ShaderMask), findsNothing);
      final scroll = tester
          .widget<SingleChildScrollView>(find.byType(SingleChildScrollView))
          .controller!;
      await tester.pump(const Duration(milliseconds: 800));
      expect(scroll.offset, 0);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 500));
      expect(scroll.offset, closeTo(19, 1));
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

      // Transition from overflowing -> fitting.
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
  testWidgets(
    'marquee resets for new metadata and stops while a route covers it',
    (tester) async {
      final title = ValueNotifier('A very long track title that will scroll');
      final navigator = GlobalKey<NavigatorState>();
      addTearDown(title.dispose);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: Scaffold(
            body: SizedBox(
              width: 100,
              child: ValueListenableBuilder<String>(
                valueListenable: title,
                builder: (_, text, _) => MarqueeText(text),
              ),
            ),
          ),
        ),
      );
      final marquee = find.byType(SingleChildScrollView, skipOffstage: false);
      ScrollController controller() =>
          tester.widget<SingleChildScrollView>(marquee).controller!;
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 500));
      expect(controller().offset, greaterThan(0));
      title.value = 'A different track title that also scrolls';
      await tester.pump();
      expect(controller().offset, 0);
      unawaited(
        navigator.currentState!.push<void>(
          MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        ),
      );
      await tester.pumpAndSettle();
      expect(marquee, findsNothing);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      expect(controller().offset, 0);
    },
  );
}
