import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('LyricsResolver (E04)', () {
    final song = SongModel({
      '_id': 42,
      'title': 'Midnight City',
      'artist': 'M83',
      'album': 'Hurry Up',
      'duration': 243000,
      'data': '/music/midnight.mp3',
    });

    test(
      'Off and Manual policies make zero unsolicited online requests',
      () async {
        final storage = FakeAppStorage();
        var onlineCalls = 0;

        // Default policy is Manual.
        final resolver = LyricsResolver(
          storage: storage,
          loadSidecar: (_) async => const [],
          loadEmbedded: (_) async => null,
          onlineService: _CountingOnlineService(() => onlineCalls++),
        );

        final resManual = await resolver.resolve(song);
        expect(resManual.sourceType, LyricsSourceType.none);
        expect(onlineCalls, 0);

        // Off blocks even forceOnline.
        await resolver.setPolicy(OnlineLyricsPolicy.off);
        final resOff = await resolver.resolve(song, forceOnline: true);
        expect(resOff.sourceType, LyricsSourceType.none);
        expect(onlineCalls, 0);
      },
    );

    test('explicit user override survives reload and hides sidecar/embedded until reset', () async {
      final storage = FakeAppStorage();
      final resolver = LyricsResolver(
        storage: storage,
        loadSidecar: (_) async => const [
          LrcLine(timestamp: Duration(seconds: 1), text: 'Sidecar line'),
        ],
        loadEmbedded: (_) async => const EmbeddedLyrics(plainText: 'Embedded'),
      );

      await resolver.saveUserOverride(song.id, '[00:05.00] User edited line');

      final overridden = await resolver.resolve(song);
      expect(overridden.sourceType, LyricsSourceType.userOverride);
      expect(overridden.lines.single.text, 'User edited line');

      // Resetting override restores offline-first priority (sidecar).
      await resolver.clearUserOverride(song.id);
      final restored = await resolver.resolve(song);
      expect(restored.sourceType, LyricsSourceType.sidecar);
      expect(restored.lines.single.text, 'Sidecar line');
    });

    test(
      'Automatic policy fetches online only when offline/cache are missing',
      () async {
        final storage = FakeAppStorage();
        await storage.setValue(HiveBox.onlineLyricsPolicyKey, 'automatic');
        var onlineCalls = 0;

        final resolver = LyricsResolver(
          storage: storage,
          loadSidecar: (_) async => const [],
          loadEmbedded: (_) async => null,
          onlineService: _CountingOnlineService(
            () => onlineCalls++,
            result: const OnlineLyricsResult(
              syncedLyrics: '[00:10.00] Online synced',
              trackName: 'Midnight City',
              artistName: 'M83',
            ),
          ),
        );

        final first = await resolver.resolve(song);
        expect(first.sourceType, LyricsSourceType.online);
        expect(first.lines.single.text, 'Online synced');
        expect(onlineCalls, 1);

        // Second resolve uses cachedOnline with 0 network calls.
        final second = await resolver.resolve(song);
        expect(second.sourceType, LyricsSourceType.cachedOnline);
        expect(onlineCalls, 1);
      },
    );
  });
}

class _CountingOnlineService extends OnlineLyricsService {
  _CountingOnlineService(this.onCall, {this.result});

  final void Function() onCall;
  final OnlineLyricsResult? result;

  @override
  Future<OnlineLyricsResult?> fetchLyrics({
    required String title,
    String? artist,
    String? album,
    int? durationMs,
  }) async {
    onCall();
    return result;
  }
}
