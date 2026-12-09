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

    test(
      'returns AppUpdateInfo with APK asset when a newer release exists',
      () async {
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
                    'browser_download_url': 'https://github.com/incrediblesy/Meloplay/releases/download/v2.1.0/meloplay-v2.1.0-arm64.apk',
                  },
                ],
              }),
            )
            ..close();
        });

        final service = UpdateCheckService(
          releaseUri: Uri.parse(
            'http://127.0.0.1:${server.port}/releases/latest',
          ),
          currentVersionProvider: () async => '2.0.2',
          supportedAbisProvider: () async => const ['arm64-v8a'],
        );
        final info = await service.checkForUpdate();

        expect(info, isNotNull);
        expect(info!.latestVersion, '2.1.0');
        expect(info.currentVersion, '2.0.2');
        expect(info.downloadUrl, endsWith('.apk'));
        expect(info.releaseNotes, contains('Folder Blacklist'));
      },
    );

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
        releaseUri: Uri.parse(
          'http://127.0.0.1:${server.port}/releases/latest',
        ),
        currentVersionProvider: () async => '2.0.2',
      );
      expect(await service.checkForUpdate(), isNull);
    });

    test('selectBestApkUrl picks matching ABI in device priority order', () {
      const splitAssets = [
        {
          'name': 'checksums.txt',
          'browser_download_url': 'https://example.com/checksums.txt',
        },
        {
          'name': 'meloplay-v2.3.1-armeabi-v7a.apk',
          'browser_download_url': 'https://example.com/armeabi-v7a.apk',
        },
        {
          'name': 'meloplay-v2.3.1-arm64-v8a.apk',
          'browser_download_url': 'https://example.com/arm64-v8a.apk',
        },
        {
          'name': 'meloplay-v2.3.1-x86_64.apk',
          'browser_download_url': 'https://example.com/x86_64.apk',
        },
      ];

      expect(
        UpdateCheckService.selectBestApkUrl(splitAssets, const [
          'arm64-v8a',
          'armeabi-v7a',
        ]),
        'https://example.com/arm64-v8a.apk',
      );
      expect(
        UpdateCheckService.selectBestApkUrl(splitAssets, const ['armeabi-v7a']),
        'https://example.com/armeabi-v7a.apk',
      );
      expect(
        UpdateCheckService.selectBestApkUrl(splitAssets, const ['x86_64']),
        'https://example.com/x86_64.apk',
      );
      // Unknown/empty ABI with only split APKs returns null (opens release page).
      expect(
        UpdateCheckService.selectBestApkUrl(splitAssets, const []),
        isNull,
      );
      // Incompatible ABI with only split APKs returns null (never guesses ARM64).
      expect(
        UpdateCheckService.selectBestApkUrl(splitAssets, const ['riscv64']),
        isNull,
      );
    });

    test(
      'selectBestApkUrl falls back to universal APK when ABI does not match',
      () {
        const assetsWithUniversal = [
          {
            'name': 'meloplay-v2.3.1-arm64-v8a.apk',
            'browser_download_url': 'https://example.com/arm64-v8a.apk',
          },
          {
            'name': 'app-release.apk',
            'browser_download_url': 'https://example.com/universal.apk',
          },
        ];

        expect(
          UpdateCheckService.selectBestApkUrl(assetsWithUniversal, const [
            'riscv64',
          ]),
          'https://example.com/universal.apk',
        );
        expect(
          UpdateCheckService.selectBestApkUrl(const [], const ['arm64-v8a']),
          isNull,
        );
      },
    );

    test(
      'checkForUpdate selects ABI-matched APK from release assets',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(server.close);

        server.listen((req) {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode({
                'tag_name': 'v2.4.0',
                'html_url': 'https://github.com/incrediblesy/Meloplay/releases/tag/v2.4.0',
                'body': 'Split APKs',
                'assets': [
                  {
                    'name': 'meloplay-v2.4.0-armeabi-v7a.apk',
                    'browser_download_url': 'https://example.com/v7a.apk',
                  },
                  {
                    'name': 'meloplay-v2.4.0-arm64-v8a.apk',
                    'browser_download_url': 'https://example.com/v8a.apk',
                  },
                ],
              }),
            )
            ..close();
        });

        final service = UpdateCheckService(
          releaseUri: Uri.parse(
            'http://127.0.0.1:${server.port}/releases/latest',
          ),
          currentVersionProvider: () async => '2.3.0',
          supportedAbisProvider: () async => const ['arm64-v8a', 'armeabi-v7a'],
        );
        final info = await service.checkForUpdate();

        expect(info, isNotNull);
        expect(info!.downloadUrl, 'https://example.com/v8a.apk');
      },
    );

    test('isTrustedOfficialUrl rejects spoofed repos, shared CDN hosts, credentials, and non-HTTPS', () {
      expect(
        UpdateCheckService.isTrustedOfficialUrl(
          'https://github.com/incrediblesy/Meloplay/releases/download/v2.4.0/meloplay-arm64-v8a.apk',
        ),
        isTrue,
      );
      expect(
        UpdateCheckService.isTrustedOfficialUrl(
          'https://github.com/evil/Meloplay/releases/download/v2.4.0/evil.apk',
        ),
        isFalse,
      );
      expect(
        UpdateCheckService.isTrustedOfficialUrl(
          'https://objects.githubusercontent.com/arbitrary-repo/evil.apk',
        ),
        isFalse,
      );
      expect(
        UpdateCheckService.isTrustedOfficialUrl(
          'https://user:pass@github.com/incrediblesy/Meloplay/releases/tag/v2.4.0',
        ),
        isFalse,
      );
      expect(
        UpdateCheckService.isTrustedOfficialUrl(
          'http://github.com/incrediblesy/Meloplay/releases/tag/v2.4.0',
        ),
        isFalse,
      );
    });

    test('checkForUpdate rejects malformed tags, redirects, and oversized payloads', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      var mode = 'malformed_tag';
      server.listen((req) {
        if (mode == 'malformed_tag') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode({
                'tag_name': 'not-a-semver',
                'html_url': 'https://github.com/incrediblesy/Meloplay/releases/tag/v9.0.0',
              }),
            )
            ..close();
        } else if (mode == 'redirect') {
          req.response
            ..statusCode = HttpStatus.found
            ..headers.set(HttpHeaders.locationHeader, 'https://evil.example')
            ..close();
        } else {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write('a' * (600 * 1024))
            ..close();
        }
      });

      final service = UpdateCheckService(
        releaseUri: Uri.parse(
          'http://127.0.0.1:${server.port}/releases/latest',
        ),
        currentVersionProvider: () async => '2.3.0',
      );

      expect(await service.checkForUpdate(), isNull);

      mode = 'redirect';
      expect(await service.checkForUpdate(), isNull);

      mode = 'oversized';
      await expectLater(
        service.checkForUpdate(throwOnError: true),
        throwsA(isA<FormatException>()),
      );
    });

    test('exact ABI classification prevents x86->x86_64 and armeabi->armeabi-v7a false matches', () {
      const assets = [
        {
          'name': 'meloplay-v2.4.1-x86_64.apk',
          'browser_download_url': 'https://example.com/x86_64.apk',
        },
        {
          'name': 'meloplay-v2.4.1-armeabi-v7a.apk',
          'browser_download_url': 'https://example.com/armeabi-v7a.apk',
        },
        {
          'name': 'meloplay-v2.4.1-custom-unknown-abi.apk',
          'browser_download_url': 'https://example.com/unknown.apk',
        },
      ];

      expect(
        UpdateCheckService.selectBestApkUrl(assets, const ['x86']),
        isNull,
      );
      expect(
        UpdateCheckService.selectBestApkUrl(assets, const ['armeabi']),
        isNull,
      );
      expect(
        UpdateCheckService.selectBestApkUrl(assets, const ['armeabi-v7a']),
        'https://example.com/armeabi-v7a.apk',
      );
      expect(
        UpdateCheckService.selectBestApkUrl(assets, const ['x86_64']),
        'https://example.com/x86_64.apk',
      );
      expect(UpdateCheckService.isValidSemVerTag('v2.5.0-beta.1'), isFalse);
      expect(
        UpdateCheckService.isValidSemVerTag(
          'v2.5.0-beta.1',
          allowPrerelease: true,
        ),
        isTrue,
      );
    });
  });
}
