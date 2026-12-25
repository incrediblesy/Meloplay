import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_color_utilities/quantize/quantizer_celebi.dart';
import 'package:material_color_utilities/score/score.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_memory_cache.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/constants/artwork_sizes.dart';

/// Extracts perceptually useful artwork colors and caches them by artwork ID.
class ArtworkColorExtractor {
  ArtworkColorExtractor._();

  static const int _cacheLimit = 256;
  static final Map<String, Color?> _cache = {};
  static final Map<String, Future<Color?>> _inFlight = {};
  static final Map<String, int> _generations = {};

  static void _remember(String key, Color? color) {
    _cache.remove(key);
    _cache[key] = color;
    while (_cache.length > _cacheLimit) {
      _cache.remove(_cache.keys.first);
    }
  }

  static String _key(int id, ArtworkKind kind) => '${kind.name}:$id';

  static Color? peek(int songId) => _cache[_key(songId, ArtworkKind.audio)];

  static Color? peekArtwork(int id, ArtworkKind kind) => _cache[_key(id, kind)];

  static Future<Color?> extractForSong(int songId) =>
      extractForArtwork(songId, ArtworkKind.audio);

  static Future<Color?> extractForArtwork(int id, ArtworkKind kind) async {
    final key = _key(id, kind);
    if (_cache.containsKey(key)) {
      final cached = _cache.remove(key);
      _cache[key] = cached;
      return cached;
    }

    return _inFlight.putIfAbsent(key, () async {
      final generation = _generations[key] ?? 0;
      try {
        final bytes = await ArtworkMemoryCache.load(
          id: id,
          type: kind,
          size: ArtworkSizes.colorSample,
        );
        final color = bytes == null || bytes.isEmpty
            ? null
            : await _extractFromBytes(bytes);
        if ((_generations[key] ?? 0) != generation) return null;
        _remember(key, color);
        return color;
      } finally {
        if ((_generations[key] ?? 0) == generation) {
          // The returned future is the extraction already being completed here.
          // ignore: unawaited_futures
          _inFlight.remove(key);
        }
      }
    });
  }

  /// Drops a color after its artwork has been replaced or refreshed.
  static void invalidate(int id, ArtworkKind kind) {
    final key = _key(id, kind);
    _cache.remove(key);
    _generations[key] = (_generations[key] ?? 0) + 1;
    if (_generations.length > _cacheLimit) {
      final oldest = _generations.keys.first;
      _generations.remove(oldest);
    }
    _inFlight.remove(key);
  }

  @visibleForTesting
  static void clearForTesting() {
    _cache.clear();
    _inFlight.clear();
    _generations.clear();
  }

  static Future<Color?> _extractFromBytes(Uint8List bytes) async {
    ui.Codec? codec;
    ui.Image? image;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 16,
        targetHeight: 16,
      );
      final frame = await codec.getNextFrame();
      image = frame.image;
      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );

      if (byteData == null) return null;

      final data = byteData.buffer.asUint8List();
      final pixels = <int>[];

      for (var i = 0; i + 3 < data.length; i += 4) {
        final a = data[i + 3];
        if (a < 128) continue;
        final r = data[i];
        final g = data[i + 1];
        final b = data[i + 2];

        // Skip near-black and near-white pixels for a richer ambient tint
        final maxC = r > g ? (r > b ? r : b) : (g > b ? g : b);
        final minC = r < g ? (r < b ? r : b) : (g < b ? g : b);
        if (maxC < 30 || minC > 235) continue;

        pixels.add(0xff000000 | (r << 16) | (g << 8) | b);
      }

      if (pixels.isEmpty) return null;
      final quantized = await QuantizerCelebi().quantize(pixels, 128);
      final ranked = Score.score(quantized.colorToCount, desired: 1);
      if (ranked.isEmpty) return null;
      return Color(ranked.first);
    } catch (_) {
      return null;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }
}
