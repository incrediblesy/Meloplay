import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/updates/update_check_service.dart';
import 'package:meloplay/src/features/library/presentation/widgets/alphabet_scrubber.dart';

void main() {
  group('P0/P1/P2 Hardening Regressions', () {
    test(
      'TagUpdateResult.fromChannel decodes typed status maps and legacy bools',
      () {
        expect(
          TagUpdateResult.fromChannel({'status': 'embedded_written'}).status,
          TagUpdateStatus.embeddedWritten,
        );
        expect(
          TagUpdateResult.fromChannel({'status': 'mediastore_only'}).status,
          TagUpdateStatus.mediaStoreOnly,
        );
        expect(
          TagUpdateResult.fromChannel({'status': 'unsupported'}).status,
          TagUpdateStatus.unsupported,
        );
        expect(
          TagUpdateResult.fromChannel({'status': 'permission_denied'}).status,
          TagUpdateStatus.permissionDenied,
        );
        expect(
          TagUpdateResult.fromChannel({'status': 'failed'}).status,
          TagUpdateStatus.failed,
        );
        expect(
          TagUpdateResult.fromChannel(true).status,
          TagUpdateStatus.embeddedWritten,
        );
        expect(
          TagUpdateResult.fromChannel(false).status,
          TagUpdateStatus.failed,
        );
      },
    );

    test(
      'UpdateCheckService.isTrustedOfficialUrl rejects untrusted or HTTP URLs',
      () {
        expect(
          UpdateCheckService.isTrustedOfficialUrl(
            'https://github.com/incrediblesy/Meloplay/releases/download/v2.3.1/meloplay-v2.3.1-arm64-v8a.apk',
          ),
          isTrue,
        );
        expect(
          UpdateCheckService.isTrustedOfficialUrl(
            'https://objects.githubusercontent.com/github-production-release-asset/123.apk',
          ),
          isFalse,
        );
        expect(
          UpdateCheckService.isTrustedOfficialUrl(
            'http://github.com/incrediblesy/Meloplay/releases/download/v2.3.1/app.apk',
          ),
          isFalse,
        );
        expect(
          UpdateCheckService.isTrustedOfficialUrl(
            'https://evil.example.com/meloplay.apk',
          ),
          isFalse,
        );
        expect(
          UpdateCheckService.isTrustedOfficialUrl(
            'https://github.com/otheruser/fake/releases/download/v1/app.apk',
          ),
          isFalse,
        );
      },
    );

    test(
      'ErrorLogger redacts local storage paths and enforces byte budget',
      () async {
        final dir = await Directory.systemTemp.createTemp('meloplay_err_test_');
        addTearDown(() async {
          if (await dir.exists()) await dir.delete(recursive: true);
        });

        final logger = ErrorLogger(
          logDirectory: dir,
          maxEntries: 50,
          maxBytes: 300,
        );
        for (var i = 0; i < 10; i++) {
          await logger.recordError(
            'Failed opening /storage/emulated/0/Music/Private_$i.mp3',
            null,
            context: 'Test',
          );
        }

        final raw = await logger.readLog();
        expect(raw.length, lessThanOrEqualTo(400));
        final redacted = await logger.readRedactedLog();
        expect(redacted, isNot(contains('/storage/emulated/0/Music/')));
        expect(redacted, contains('<redacted-path>'));
      },
    );

    test('AlphabetScrubber.indexKeyFor handles accented Latin, Cyrillic, and symbols', () {
      expect(AlphabetScrubber.indexKeyFor('Éclair'), 'E');
      expect(AlphabetScrubber.indexKeyFor('Ñoño'), 'N');
      expect(AlphabetScrubber.indexKeyFor('Ёжик'), 'Е');
      expect(AlphabetScrubber.indexKeyFor('Привет'), 'П');
      expect(AlphabetScrubber.indexKeyFor('123 Track'), '#');
      expect(AlphabetScrubber.indexKeyFor('   '), '#');

      expect(
        AlphabetScrubber.buildLettersForTitles(const [
          '100 Miles',
          'Apple',
          'África',
          'Привет',
          'Песня',
        ]),
        ['#', 'A', 'П'],
      );
    });
  });
}
