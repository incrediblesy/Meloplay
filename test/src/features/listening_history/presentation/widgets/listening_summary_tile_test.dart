import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/features/listening_history/presentation/widgets/listening_summary_tile.dart';

void main() {
  testWidgets('shows summary metric and period delta', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ListeningSummaryTile(
            icon: Icons.schedule_rounded,
            label: 'Listening time',
            value: '2 hours 5 minutes',
            deltaLabel: '+12% vs previous period',
            isPositiveDelta: true,
          ),
        ),
      ),
    );

    expect(find.text('Listening time'), findsOneWidget);
    expect(find.text('2 hours 5 minutes'), findsOneWidget);
    expect(find.text('+12% vs previous period'), findsOneWidget);
  });
}
