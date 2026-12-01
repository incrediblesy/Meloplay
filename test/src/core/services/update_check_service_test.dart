import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/update_check_service.dart';

void main() {
  group('UpdateCheckService', () {
    test('isNewerVersion compares SemVer tags accurately', () {
      expect(UpdateCheckService.isNewerVersion('v2.1.0', '2.0.2'), isTrue);
      expect(UpdateCheckService.isNewerVersion('2.0.3', '2.0.2'), isTrue);
      expect(UpdateCheckService.isNewerVersion('v3.0.0', '2.9.9'), isTrue);
      expect(UpdateCheckService.isNewerVersion('v2.0.2', '2.0.2'), isFalse);
      expect(UpdateCheckService.isNewerVersion('v2.0.1', '2.0.2'), isFalse);
      expect(UpdateCheckService.isNewerVersion('v2.0.2+5', '2.0.2'), isFalse);
    });

    test('returns AppUpdateInfo with APK asset when a newer release exists', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'tag_name': 'v2.1.0',
              'html_url': 'https://github.com/incrediblesy/Meloplay/releases/tag/v2.1.0',
              'body': '- Folder Blacklist\n- Home Widget',
              'assets': [
                {
                  'name': 'meloplay-v2.1.0-arm64.apk',
                  'browser_download_url':
                      'https://github.com/incrediblesy/Meloplay/releases/download/v2.1.0/meloplay-v2.1.0-arm64.apk',
                },
              ],
            }),
          )
          ..close();
      });

      final service = UpdateCheckService(
        releaseUri: Uri.parse('http://127.0.0.1:${server.port}/releases/latest'),
        currentVersionProvider: () async => '2.0.2',
      );
      final info = await service.checkForUpdate();

      expect(info, isNotNull);
      expect(info!.latestVersion, '2.1.0');
      expect(info.currentVersion, '2.0.2');
      expect(info.downloadUrl, endsWith('.apk'));
      expect(info.releaseNotes, contains('Folder Blacklist'));
    });

    test('returns null when already on latest version', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'tag_name': 'v2.0.2',
              'html_url': 'https://github.com/incrediblesy/Meloplay/releases/tag/v2.0.2',
            }),
          )
          ..close();
      });

      final service = UpdateCheckService(
        releaseUri: Uri.parse('http://127.0.0.1:${server.port}/releases/latest'),
        currentVersionProvider: () async => '2.0.2',
      );
      expect(await service.checkForUpdate(), isNull);
    });
  });
}
