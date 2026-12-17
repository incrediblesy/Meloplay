import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/lyrics/data/current_track_lyrics_cache.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

void main() {
  test(
    'reopen reuses the result and an older track cannot replace it',
    () async {
      final first = SongModel({'_id': 1, '_data': '/music/first.mp3'});
      final second = SongModel({'_id': 2, '_data': '/music/second.mp3'});
      final oldRead = Completer<List<LrcLine>>();
      var reads = 0;
      final resolver = LyricsResolver(
        loadSidecar: (path) {
          reads++;
          return path == first.data
              ? oldRead.future
              : Future.value(const [
                  LrcLine(timestamp: Duration.zero, text: 'Second'),
                ]);
        },
      );
      final cache = CurrentTrackLyricsCache();
      final old = cache.resolve(first, resolver);
      expect(cache.resolve(first, resolver), same(old));
      final current = await cache.resolve(second, resolver);
      oldRead.complete(const [
        LrcLine(timestamp: Duration.zero, text: 'First'),
      ]);
      await old;
      expect(cache.peek(second, resolver), same(current));
      expect(await cache.resolve(second, resolver), same(current));
      expect(reads, 2);

      cache.clear();
      expect(cache.peek(second, resolver), isNull);
      await cache.resolve(second, resolver);
      expect(reads, 3);
    },
  );
}
