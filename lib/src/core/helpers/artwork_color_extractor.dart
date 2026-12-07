import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/shared/songs/cached_artwork.dart';
import 'package:meloplay/src/core/media/media_library.dart';

/// Lightweight, dependency-free dominant color extractor for album artwork.
/// Decodes at 16x16 and caches extracted colors by song ID.
class ArtworkColorExtractor {
  ArtworkColorExtractor._();

  static final Map<String, Color?> _cache = {};

  static String _key(int id, ArtworkKind kind) => '${kind.name}:$id';

  static Color? peek(int songId) => _cache[_key(songId, ArtworkKind.audio)];

  static Color? peekArtwork(int id, ArtworkKind kind) =>
      _cache[_key(id, kind)];

  static Future<Color?> extractForSong(int songId) =>
      extractForArtwork(songId, ArtworkKind.audio);

  static Future<Color?> extractForArtwork(int id, ArtworkKind kind) async {
    final key = _key(id, kind);
    if (_cache.containsKey(key)) {
      return _cache[key];
    }

    final bytes = await ArtworkMemoryCache.load(
      id: id,
      type: kind,
      size: 96,
    );
    if (bytes == null || bytes.isEmpty) {
      _cache[key] = null;
      return null;
    }

    final color = await _extractFromBytes(bytes);
    _cache[key] = color;
    return color;
  }

  static Future<Color?> _extractFromBytes(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 16,
        targetHeight: 16,
      );
      final frame = await codec.getNextFrame();
      final byteData = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      codec.dispose();

      if (byteData == null) return null;

      final data = byteData.buffer.asUint8List();
      int rSum = 0;
      int gSum = 0;
      int bSum = 0;
      int count = 0;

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

        rSum += r;
        gSum += g;
        bSum += b;
        count++;
      }

      if (count == 0) return null;
      return Color.fromARGB(
        255,
        (rSum ~/ count).clamp(0, 255),
        (gSum ~/ count).clamp(0, 255),
        (bSum ~/ count).clamp(0, 255),
      );
    } catch (_) {
      return null;
    }
  }
}
