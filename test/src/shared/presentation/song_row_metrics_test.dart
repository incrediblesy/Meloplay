import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/presentation/layout/song_row_metrics.dart';

void main() {
  testWidgets(
    'row extent grows for large text and keeps comfortable baseline',
    (tester) async {
      late double normalExtent;
      late double scaledExtent;

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              normalExtent = SongRowMetrics.extent(context);
              return MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: Builder(
                  builder: (scaledContext) {
                    scaledExtent = SongRowMetrics.extent(scaledContext);
                    return const SizedBox.shrink();
                  },
                ),
              );
            },
          ),
        ),
      );

      expect(normalExtent, 68);
      expect(scaledExtent, greaterThan(normalExtent));
      expect(scaledExtent, greaterThanOrEqualTo(78));
    },
  );
}
