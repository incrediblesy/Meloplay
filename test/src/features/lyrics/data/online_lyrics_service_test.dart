import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';

void main() {
  group('OnlineLyricsService', () {
    test('cleanTag strips video/audio/quality noise and file extensions', () {
      expect(
        OnlineLyricsService.cleanTag('Blinding Lights (Official Video).mp3'),
        'Blinding Lights',
      );
      expect(
        OnlineLyricsService.cleanTag('Starboy [320kbps] (Official Audio)'),
        'Starboy',
      );
      expect(
        OnlineLyricsService.cleanTag('Midnight City (Remastered)'),
        'Midnight City',
      );
    });

    test('fetches exact match synced lyrics from /api/get', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) {
        if (req.uri.path == '/api/get') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode({
                'syncedLyrics': '[00:01.00] Hello world',
                'plainLyrics': 'Hello world',
                'instrumental': false,
              }),
            )
            ..close();
        } else {
          req.response
            ..statusCode = HttpStatus.notFound
            ..close();
        }
      });

      final service = OnlineLyricsService(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
      );
      final result = await service.fetchLyrics(
        title: 'Hello (Official Video)',
        artist: 'Artist',
        durationMs: 200000,
      );

      expect(result, isNotNull);
      expect(result!.hasSynced, isTrue);
      expect(result.syncedLyrics, '[00:01.00] Hello world');
    });

    test('falls back to /api/search when /api/get returns 404 and prefers synced + closest duration', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) {
        if (req.uri.path == '/api/get') {
          req.response
            ..statusCode = HttpStatus.notFound
            ..close();
        } else if (req.uri.path == '/api/search') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode([
                {
                  'duration': 200,
                  'plainLyrics': 'Plain only',
                  'syncedLyrics': null,
                  'instrumental': false,
                },
                {
                  'duration': 310,
                  'syncedLyrics': '[00:05.00] Far duration synced',
                  'plainLyrics': 'Far duration',
                  'instrumental': false,
                },
                {
                  'duration': 201,
                  'syncedLyrics': '[00:02.00] Exact duration synced',
                  'plainLyrics': 'Exact duration',
                  'instrumental': false,
                },
              ]),
            )
            ..close();
        }
      });

      final service = OnlineLyricsService(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
      );
      final result = await service.fetchLyrics(
        title: 'Track',
        artist: 'Artist',
        durationMs: 200000,
      );

      expect(result, isNotNull);
      expect(result!.syncedLyrics, '[00:02.00] Exact duration synced');
    });

    test('handles instrumental tracks cleanly', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.ok
          ..headers.contentType = ContentType.json
          ..write(
            jsonEncode({
              'syncedLyrics': null,
              'plainLyrics': null,
              'instrumental': true,
            }),
          )
          ..close();
      });

      final service = OnlineLyricsService(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
      );
      final result = await service.fetchLyrics(
        title: 'Intro',
        artist: 'Composer',
      );

      expect(result, isNotNull);
      expect(result!.instrumental, isTrue);
      expect(result.isEmpty, isFalse);
    });

    test('throws OnlineLyricsException on HTTP 500 server error', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) {
        req.response
          ..statusCode = HttpStatus.internalServerError
          ..close();
      });

      final service = OnlineLyricsService(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
      );

      await expectLater(
        service.fetchLyrics(title: 'Song', artist: 'Artist'),
        throwsA(isA<OnlineLyricsException>()),
      );
    });

    test('uses q= search fallback when artist is <unknown> and returns null on 404', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      String? seenQuery;
      server.listen((req) {
        seenQuery = req.uri.queryParameters['q'];
        req.response
          ..statusCode = HttpStatus.notFound
          ..close();
      });

      final service = OnlineLyricsService(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
      );
      final result = await service.fetchLyrics(
        title: 'Mystery Track (Lyrics).mp3',
        artist: '<unknown>',
      );

      expect(seenQuery, 'Mystery Track');
      expect(result, isNull);
    });

    test('rejects malformed JSON, redirects, and oversized payloads', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      var mode = 'malformed';
      server.listen((req) {
        if (mode == 'malformed') {
          req.response
            ..statusCode = HttpStatus.ok
            ..write('{invalid-json')
            ..close();
        } else if (mode == 'redirect') {
          req.response
            ..statusCode = HttpStatus.movedPermanently
            ..headers.set(HttpHeaders.locationHeader, 'https://evil.example')
            ..close();
        } else {
          req.response
            ..statusCode = HttpStatus.ok
            ..write('x' * (600 * 1024))
            ..close();
        }
      });

      final service = OnlineLyricsService(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
      );

      await expectLater(
        service.fetchLyrics(title: 'Song', artist: 'Artist'),
        throwsA(isA<OnlineLyricsException>()),
      );

      mode = 'redirect';
      await expectLater(
        service.fetchLyrics(title: 'Song', artist: 'Artist'),
        throwsA(isA<OnlineLyricsException>()),
      );

      mode = 'oversized';
      await expectLater(
        service.fetchLyrics(title: 'Song', artist: 'Artist'),
        throwsA(isA<OnlineLyricsException>()),
      );
    });

    test('wrong-artist synced candidate cannot outrank correct-artist plain lyrics', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);

      server.listen((req) {
        if (req.uri.path == '/api/get') {
          req.response
            ..statusCode = HttpStatus.notFound
            ..close();
        } else if (req.uri.path == '/api/search') {
          req.response
            ..statusCode = HttpStatus.ok
            ..headers.contentType = ContentType.json
            ..write(
              jsonEncode([
                {
                  'trackName': 'Track',
                  'artistName': 'Wrong Artist',
                  'duration': 200,
                  'syncedLyrics': '[00:01.00] Wrong artist synced',
                },
                {
                  'trackName': 'Track (Live)',
                  'artistName': 'Right Artist',
                  'duration': 200,
                  'syncedLyrics': '[00:01.00] Live version synced',
                },
                {
                  'trackName': 'Track',
                  'artistName': 'Right Artist',
                  'duration': 200,
                  'plainLyrics': 'Correct plain lyrics',
                },
              ]),
            )
            ..close();
        }
      });

      final service = OnlineLyricsService(
        baseUri: Uri.parse('http://127.0.0.1:${server.port}'),
      );
      final result = await service.fetchLyrics(
        title: 'Track',
        artist: 'Right Artist',
        durationMs: 200000,
      );

      expect(result, isNotNull);
      expect(result!.plainLyrics, 'Correct plain lyrics');
      expect(result.hasSynced, isFalse);
    });
  });
}
