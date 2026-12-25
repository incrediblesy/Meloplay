import 'dart:convert';
import 'dart:typed_data';

import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/metadata/data/metadata_byte_source.dart';
import 'package:meloplay/src/features/metadata/data/metadata_models.dart';

/// Bounded parser for M4A/MP4 embedded lyrics and ReplayGain atoms.
class Mp4MetadataParser {
  Mp4MetadataParser._();

  static const int maxItems = 256;
  static const int maxDepth = 8;
  static const int maxAtoms = 512;
  static const int maxPayloadBytes = 512 * 1024;
  static const int maxLyricsBytes = 128 * 1024;

  static Future<AudioEmbeddedMetadata> parseFromSource(
    SeekableByteSource source,
  ) async {
    final atomCounter = _AtomBudgetCounter();
    final ilstRange = await _findMp4IlstFromSource(
      source,
      0,
      source.length,
      depth: 0,
      budget: atomCounter,
    );
    if (ilstRange == null) return const AudioEmbeddedMetadata();
    final ilstLen = ilstRange.$2 - ilstRange.$1;
    if (ilstLen <= 0 || ilstLen > maxPayloadBytes) {
      return const AudioEmbeddedMetadata();
    }
    final ilstBytes = await source.readAt(ilstRange.$1, ilstLen);
    if (ilstBytes.length != ilstLen) return const AudioEmbeddedMetadata();
    return _parseMp4IlstBytes(ilstBytes, 0, ilstBytes.length);
  }

  static Future<(int, int)?> _findMp4IlstFromSource(
    SeekableByteSource source,
    int start,
    int end, {
    required int depth,
    required _AtomBudgetCounter budget,
  }) async {
    if (depth > maxDepth) return null;
    var pos = start;
    while (pos + 8 <= end && budget.count < maxAtoms) {
      final hdr = await source.readAt(pos, 8);
      if (hdr.length < 8) break;
      final size32 = _readUint32BigEndian(hdr, 0);
      final type = String.fromCharCodes(hdr.sublist(4, 8));

      int headerSize = 8;
      int atomSize;
      if (size32 == 1) {
        if (pos + 16 > end) break;
        final ext = await source.readAt(pos + 8, 8);
        if (ext.length < 8) break;
        final size64 = _readUint64BigEndian(ext, 0);
        if (size64 == null || size64 < 16) break;
        headerSize = 16;
        atomSize = size64;
      } else if (size32 == 0) {
        atomSize = end - pos;
      } else {
        if (size32 < 8) break;
        atomSize = size32;
      }

      if (atomSize < headerSize || pos + atomSize > end) break;
      final atomEnd = pos + atomSize;
      if (atomEnd <= pos) break; // Forward-progress guard.
      budget.count++;

      if (type == 'ilst') {
        return (pos + headerSize, atomEnd);
      }
      if (type == 'moov' || type == 'udta') {
        final found = await _findMp4IlstFromSource(
          source,
          pos + headerSize,
          atomEnd,
          depth: depth + 1,
          budget: budget,
        );
        if (found != null) return found;
      } else if (type == 'meta' && pos + headerSize + 4 <= atomEnd) {
        final found = await _findMp4IlstFromSource(
          source,
          pos + headerSize + 4,
          atomEnd,
          depth: depth + 1,
          budget: budget,
        );
        if (found != null) return found;
      }
      pos = atomEnd;
    }
    return null;
  }

  // ==================== M4A / MP4 ====================

  static AudioEmbeddedMetadata parse(Uint8List bytes) {
    final ilst = _findMp4Ilst(bytes, 0, bytes.length, depth: 0);
    if (ilst == null) return const AudioEmbeddedMetadata();
    return _parseMp4IlstBytes(bytes, ilst.$1, ilst.$2);
  }

  static AudioEmbeddedMetadata _parseMp4IlstBytes(
    Uint8List bytes,
    int start,
    int end,
  ) {
    List<LrcLine> syncedLines = const [];
    String? plainLyrics;
    double? trackGain;
    double? trackPeak;
    double? albumGain;
    double? albumPeak;

    var pos = start;
    var atomCount = 0;
    while (pos + 8 <= end && atomCount < maxItems) {
      final size = _readBigEndianInt(bytes, pos);
      if (size < 8 || pos + size > end) break;
      atomCount++;
      final typeBytes = bytes.sublist(pos + 4, pos + 8);
      final atomEnd = pos + size;

      // ©lyr = 0xA9 'l' 'y' 'r'
      if (typeBytes[0] == 0xA9 &&
          typeBytes[1] == 0x6C &&
          typeBytes[2] == 0x79 &&
          typeBytes[3] == 0x72) {
        final text = _extractMp4DataText(bytes, pos + 8, atomEnd);
        if (text != null && text.trim().isNotEmpty) {
          final parsed = LrcParser.parse(text);
          if (parsed.isNotEmpty && syncedLines.isEmpty) {
            syncedLines = parsed;
          } else {
            plainLyrics ??= text.trim();
          }
        }
      } else if (typeBytes[0] == 0x2D &&
          typeBytes[1] == 0x2D &&
          typeBytes[2] == 0x2D &&
          typeBytes[3] == 0x2D) {
        // '----' freeform iTunes atom (mean + name + data)
        final kv = _extractMp4Freeform(bytes, pos + 8, atomEnd);
        if (kv != null) {
          final key = kv.$1.trim().toUpperCase();
          final val = kv.$2.trim();
          if (key == 'REPLAYGAIN_TRACK_GAIN') {
            trackGain ??= _parseGainDb(val);
          } else if (key == 'REPLAYGAIN_TRACK_PEAK') {
            trackPeak ??= _parsePeak(val);
          } else if (key == 'REPLAYGAIN_ALBUM_GAIN') {
            albumGain ??= _parseGainDb(val);
          } else if (key == 'REPLAYGAIN_ALBUM_PEAK') {
            albumPeak ??= _parsePeak(val);
          }
        }
      }

      pos = atomEnd;
    }

    return _buildMetadata(
      syncedLines: syncedLines,
      plainLyrics: plainLyrics,
      trackGain: trackGain,
      trackPeak: trackPeak,
      albumGain: albumGain,
      albumPeak: albumPeak,
    );
  }

  static (int, int)? _findMp4Ilst(
    Uint8List bytes,
    int start,
    int end, {
    required int depth,
  }) {
    if (depth > 6) return null;
    var pos = start;
    var count = 0;
    while (pos + 8 <= end && count < maxItems) {
      final size = _readBigEndianInt(bytes, pos);
      if (size < 8 || pos + size > end) break;
      count++;
      final type = String.fromCharCodes(bytes.sublist(pos + 4, pos + 8));
      final atomEnd = pos + size;
      if (type == 'ilst') {
        return (pos + 8, atomEnd);
      }
      if (type == 'moov' || type == 'udta') {
        final found = _findMp4Ilst(bytes, pos + 8, atomEnd, depth: depth + 1);
        if (found != null) return found;
      } else if (type == 'meta' && pos + 12 <= atomEnd) {
        // 'meta' is a full box with 4 bytes of version/flags before children.
        final found = _findMp4Ilst(bytes, pos + 12, atomEnd, depth: depth + 1);
        if (found != null) return found;
      }
      pos = atomEnd;
    }
    return null;
  }

  static String _decodeUtf16Be(List<int> bytes) {
    final units = <int>[];
    for (var i = 0; i + 1 < bytes.length; i += 2) {
      final unit = (bytes[i] << 8) | bytes[i + 1];
      if (unit != 0) units.add(unit);
    }
    return String.fromCharCodes(units);
  }

  static String? _extractMp4DataText(Uint8List bytes, int start, int end) {
    var pos = start;
    while (pos + 8 <= end) {
      final size = _readBigEndianInt(bytes, pos);
      if (size < 8 || pos + size > end) break;
      final type = String.fromCharCodes(bytes.sublist(pos + 4, pos + 8));
      if (type == 'data' && size > 16 && size - 16 <= maxLyricsBytes) {
        final dataType = _readBigEndianInt(bytes, pos + 8) & 0xFFFFFF;
        final payload = bytes.sublist(pos + 16, pos + size);
        if (dataType == 2) {
          return _decodeUtf16Be(payload);
        }
        if (dataType != 0 && dataType != 1) return null;
        return utf8.decode(payload, allowMalformed: true);
      }
      pos += size;
    }
    return null;
  }

  static (String, String)? _extractMp4Freeform(
    Uint8List bytes,
    int start,
    int end,
  ) {
    String? name;
    String? value;
    var pos = start;
    while (pos + 8 <= end) {
      final size = _readBigEndianInt(bytes, pos);
      if (size < 8 || pos + size > end) break;
      final type = String.fromCharCodes(bytes.sublist(pos + 4, pos + 8));
      if (type == 'name' && size > 12) {
        name = utf8.decode(
          bytes.sublist(pos + 12, pos + size),
          allowMalformed: true,
        );
      } else if (type == 'data' && size > 16 && size - 16 <= 256) {
        value = utf8.decode(
          bytes.sublist(pos + 16, pos + size),
          allowMalformed: true,
        );
      }
      pos += size;
    }
    if (name != null && value != null) return (name, value);
    return null;
  }

  static AudioEmbeddedMetadata _buildMetadata({
    required List<LrcLine> syncedLines,
    required String? plainLyrics,
    required double? trackGain,
    required double? trackPeak,
    required double? albumGain,
    required double? albumPeak,
  }) {
    final lyrics =
        syncedLines.isNotEmpty ||
            (plainLyrics != null && plainLyrics.isNotEmpty)
        ? EmbeddedLyrics(syncedLines: syncedLines, plainText: plainLyrics)
        : null;
    final replayGain =
        trackGain != null ||
            trackPeak != null ||
            albumGain != null ||
            albumPeak != null
        ? ReplayGainTags(
            trackGainDb: trackGain,
            trackPeak: trackPeak,
            albumGainDb: albumGain,
            albumPeak: albumPeak,
          )
        : null;
    return AudioEmbeddedMetadata(lyrics: lyrics, replayGain: replayGain);
  }

  static double? _parseGainDb(String raw) {
    final cleaned = raw.trim().replaceAll(
      RegExp(r'\s*dB$', caseSensitive: false),
      '',
    );
    final value = double.tryParse(cleaned);
    if (value == null || !value.isFinite) return null;
    return value;
  }

  static double? _parsePeak(String raw) {
    final value = double.tryParse(raw.trim());
    if (value == null || !value.isFinite || value <= 0) return null;
    return value;
  }

  static int _readBigEndianInt(Uint8List bytes, int offset) =>
      (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];

  static int _readUint32BigEndian(Uint8List bytes, int offset) =>
      ((bytes[offset] & 0xFF) << 24) |
      ((bytes[offset + 1] & 0xFF) << 16) |
      ((bytes[offset + 2] & 0xFF) << 8) |
      (bytes[offset + 3] & 0xFF);

  static int? _readUint64BigEndian(Uint8List bytes, int offset) {
    final hi = _readUint32BigEndian(bytes, offset);
    final lo = _readUint32BigEndian(bytes, offset + 4);
    if (hi > 3) return null;
    return (hi * 0x100000000) + lo;
  }
}

class _AtomBudgetCounter {
  int count = 0;
}
