import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/features/settings/presentation/widgets/error_logs_sheet.dart';

class _InMemoryErrorLogger extends ErrorLogger {
  _InMemoryErrorLogger([this._content = '']);

  String _content;

  @override
  Future<String> readLog() async => _content;

  @override
  Future<void> clear() async {
    _content = '';
  }
}

Widget _wrap(Widget child) {
  return MaterialApp(
    localizationsDelegates: const [AppLocalizations.delegate],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  group('ErrorLogsSheetContent', () {
    testWidgets('shows empty state when no logs exist', (tester) async {
      final logger = _InMemoryErrorLogger();

      await tester.pumpWidget(_wrap(ErrorLogsSheetContent(logger: logger)));
      await tester.pumpAndSettle();

      expect(find.text('No errors recorded'), findsOneWidget);
    });

    testWidgets('displays recorded errors and clears them on Clear tap', (
      tester,
    ) async {
      final logger = _InMemoryErrorLogger('[2026-01-01] [UnitTest] Test boom');

      await tester.pumpWidget(_wrap(ErrorLogsSheetContent(logger: logger)));
      await tester.pumpAndSettle();

      final selectable = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      expect(selectable.data, contains('Test boom'));

      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();

      expect(find.text('No errors recorded'), findsOneWidget);
      expect(await logger.readLog(), isEmpty);
    });

    testWidgets('redacts sensitive storage paths in displayed logs', (
      tester,
    ) async {
      final logger = _InMemoryErrorLogger(
        '[2026-01-01] [UnitTest] Failed /storage/emulated/0/Music/secret.mp3',
      );

      await tester.pumpWidget(_wrap(ErrorLogsSheetContent(logger: logger)));
      await tester.pumpAndSettle();

      final selectable = tester.widget<SelectableText>(
        find.byType(SelectableText),
      );
      expect(selectable.data, isNot(contains('secret.mp3')));
      expect(selectable.data, contains('<redacted-path>'));
    });
  });
}
