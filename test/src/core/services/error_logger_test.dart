import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/error_logger.dart';

void main() {
  group('ErrorLogger', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('meloplay_err_test_');
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'records errors to bounded ring buffer and persists to disk',
      () async {
        final logger = ErrorLogger(logDirectory: tempDir, maxEntries: 2);

        await logger.recordError(
          StateError('first'),
          StackTrace.current,
          context: 'UnitTest',
        );
        await logger.recordError(
          ArgumentError('second'),
          StackTrace.current,
          context: 'UnitTest',
        );
        await logger.recordError(
          const FormatException('third'),
          StackTrace.current,
          context: 'UnitTest',
        );

        expect(logger.entries, hasLength(2));
        expect(logger.entries.first, contains('second'));
        expect(logger.entries.last, contains('third'));

        final logContent = await logger.readLog();
        expect(logContent, isNot(contains('first')));
        expect(logContent, contains('second'));
        expect(logContent, contains('third'));

        await logger.clear();
        expect(logger.entries, isEmpty);
        expect(await logger.readLog(), isEmpty);
      },
    );
  });
}
