import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_memory_cache.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class _ArtworkLibrary extends MediaLibrary {
  Uint8List? bytes;
  Completer<Uint8List?>? pending;
  int calls = 0;

  @override
  Future<Uint8List?> queryArtwork(
    int id,
    ArtworkKind kind, {
    ArtworkImageFormat format = ArtworkImageFormat.jpeg,
    int size = 256,
    int quality = 90,
  }) async {
    calls++;
    if (pending != null) return pending!.future;
    return bytes;
  }
}

void main() {
  setUp(ArtworkMemoryCache.clear);

  test('invalidation clears only the matching artwork pair', () async {
    final library = _ArtworkLibrary()..bytes = Uint8List.fromList([1, 2, 3]);
    final key = ArtworkMemoryCache.keyFor(5, ArtworkKind.audio, 160);
    final otherKey = ArtworkMemoryCache.keyFor(6, ArtworkKind.audio, 160);

    expect(
      await ArtworkMemoryCache.load(
        id: 5,
        type: ArtworkKind.audio,
        size: 160,
        audioQuery: library,
      ),
      [1, 2, 3],
    );
    await ArtworkMemoryCache.load(
      id: 6,
      type: ArtworkKind.audio,
      size: 160,
      audioQuery: library,
    );
    expect(ArtworkMemoryCache.contains(key), isTrue);
    expect(ArtworkMemoryCache.contains(otherKey), isTrue);

    ArtworkMemoryCache.invalidate(5, ArtworkKind.audio);
    expect(ArtworkMemoryCache.contains(key), isFalse);
    expect(ArtworkMemoryCache.contains(otherKey), isTrue);

    library.bytes = Uint8List.fromList([4, 5]);
    library.calls = 0;
    final reloaded = await ArtworkMemoryCache.load(
      id: 5,
      type: ArtworkKind.audio,
      size: 160,
      audioQuery: library,
    );
    expect(library.calls, 1);
    expect(reloaded, [4, 5]);
  });

  test('invalidation rejects an in-flight load when it completes', () async {
    final library = _ArtworkLibrary()..pending = Completer<Uint8List?>();
    final key = ArtworkMemoryCache.keyFor(7, ArtworkKind.audio, 160);
    final future = ArtworkMemoryCache.load(
      id: 7,
      type: ArtworkKind.audio,
      size: 160,
      audioQuery: library,
    );
    await Future<void>.delayed(Duration.zero);
    expect(library.calls, 1);

    ArtworkMemoryCache.invalidate(7, ArtworkKind.audio);
    library.pending!.complete(Uint8List.fromList([9]));
    expect(await future, [9]);
    expect(ArtworkMemoryCache.contains(key), isFalse);

    library
      ..pending = null
      ..bytes = Uint8List.fromList([10]);
    expect(
      await ArtworkMemoryCache.load(
        id: 7,
        type: ArtworkKind.audio,
        size: 160,
        audioQuery: library,
      ),
      [10],
    );
    expect(library.calls, 2);
  });
}
