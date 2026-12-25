import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  testWidgets('AppScope resolves registered services and falls back safely', (
    tester,
  ) async {
    final storage = FakeAppStorage();
    AppStorage? resolved;
    Object? unregistered;

    await tester.pumpWidget(
      AppScope(
        resolve: (type) => type == AppStorage ? storage : null,
        child: Builder(
          builder: (context) {
            resolved = AppScope.maybe<AppStorage>(context);
            unregistered = AppScope.maybe<Object>(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(resolved, same(storage));
    expect(unregistered, isNull);

    AppStorage? absent;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          absent = AppScope.maybe<AppStorage>(context);
          return const SizedBox.shrink();
        },
      ),
    );
    expect(absent, isNull);
    expect(tester.takeException(), isNull);
  });
}
