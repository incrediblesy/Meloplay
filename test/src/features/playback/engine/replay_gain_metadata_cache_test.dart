import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/features/playback/engine/replay_gain_metadata_cache.dart';

void main() {
  group('ReplayGainMetadataCache', () {
    test('refreshes least-recently-used order and bounds entries', () {
      final cache = ReplayGainMetadataCache(maxEntries: 2);
      const first = ReplayGainTags(trackGainDb: -1);
      const second = ReplayGainTags(trackGainDb: -2);
      const third = ReplayGainTags(trackGainDb: -3);

      cache.put('first', first);
      cache.put('second', second);
      expect(cache.get('first'), (found: true, tags: first));
      cache.put('third', third);

      expect(cache.length, 2);
      expect(cache.get('first'), (found: true, tags: first));
      expect(cache.get('second').found, isFalse);
      expect(cache.get('third'), (found: true, tags: third));
    });

    test('caches missing metadata and invalidates matching file versions', () {
      final cache = ReplayGainMetadataCache();
      cache.put('/music/one.mp3|10|20', null);
      cache.put('/music/one.mp3|11|21', const ReplayGainTags(trackPeak: 0.9));
      cache.put('/music/two.mp3|12|22', const ReplayGainTags(trackGainDb: -4));

      expect(cache.get('/music/one.mp3|10|20'), (found: true, tags: null));
      cache.invalidate('/music/one.mp3');

      expect(cache.get('/music/one.mp3|10|20').found, isFalse);
      expect(cache.get('/music/one.mp3|11|21').found, isFalse);
      expect(cache.get('/music/two.mp3|12|22').found, isTrue);
      cache.invalidate();
      expect(cache.length, 0);
    });
  });
}
