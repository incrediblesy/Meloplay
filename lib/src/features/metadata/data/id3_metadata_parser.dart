import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/metadata/data/metadata_models.dart';

/// Parses ID3v2.3/2.4 embedded lyrics and ReplayGain text frames.
class Id3MetadataParser {
  Id3MetadataParser._();

  static const int maxItems = 256;
  static const int maxLyricsBytes = 128 * 1024;

  static AudioEmbeddedMetadata parse(Uint8List bytes) {
    final major = bytes[3];
    if (major != 3 && major != 4) return const AudioEmbeddedMetadata();
    final flags = bytes[5];
    final unsync = (flags & 0x80) != 0;
    if (unsync) return const AudioEmbeddedMetadata();

    final tagSize = _readSyncSafeInt(bytes, 6);
    if (tagSize <= 0) return const AudioEmbeddedMetadata();
    final tagEnd = math.min(bytes.length, 10 + tagSize);

    var pos = 10;
    if ((flags & 0x40) != 0) {
      if (pos + 4 > tagEnd) return const AudioEmbeddedMetadata();
      final extSize = major == 4
          ? _readSyncSafeInt(bytes, pos)
          : _readBigEndianInt(bytes, pos);
      pos += major == 4 ? extSize : (4 + extSize);
    }

    List<LrcLine> syncedLines = const [];
    String? plainLyrics;
    double? trackGain;
    double? trackPeak;
    double? albumGain;
    double? albumPeak;

    var frameCount = 0;
    while (pos + 10 <= tagEnd && frameCount < maxItems) {
      if (bytes[pos] == 0) break; // Padding
      final id = String.fromCharCodes(bytes.sublist(pos, pos + 4));
      final frameSize = major == 4
          ? _readSyncSafeInt(bytes, pos + 4)
          : _readBigEndianInt(bytes, pos + 4);
      final flag2 = bytes[pos + 9];
      pos += 10;
      if (frameSize <= 0 || pos + frameSize > tagEnd) break;
      frameCount++;

      // Skip compressed/encrypted/unsynchronized frames using version-specific
      // format flags (v2.3: compression/encryption/grouping; v2.4: grouping/
      // compression/encryption/unsync/data-length-indicator).
      final unsupportedFrame = major == 3
          ? (flag2 & 0xE0) != 0
          : (flag2 & 0x4F) != 0;
      if (!unsupportedFrame && frameSize <= maxLyricsBytes) {
        final payload = bytes.sublist(pos, pos + frameSize);
        if (id == 'SYLT' && syncedLines.isEmpty) {
          syncedLines = parseSyltFrame(payload);
        } else if (id == 'USLT' && plainLyrics == null) {
          final text = parseUsltFrame(payload);
          if (text != null && text.trim().isNotEmpty) {
            final parsedLrc = LrcParser.parse(text);
            if (parsedLrc.isNotEmpty && syncedLines.isEmpty) {
              syncedLines = parsedLrc;
            } else {
              plainLyrics = text.trim();
            }
          }
        } else if (id == 'TXXX') {
          final kv = parseTxxxFrame(payload);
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
      }
      pos += frameSize;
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

  static String? parseUsltFrame(Uint8List payload) {
    if (payload.length < 5) return null;
    final encoding = payload[0];
    // Skip encoding (1 byte) + language (3 bytes).
    final descEnd = _findStringTerminator(payload, 4, encoding);
    if (descEnd < 0) return null;
    final textStart = descEnd + _terminatorWidth(encoding);
    if (textStart >= payload.length) return null;
    return _decodeId3String(payload.sublist(textStart), encoding);
  }

  static List<LrcLine> parseSyltFrame(Uint8List payload) {
    // encoding (1) + lang (3) + timestamp format (1) + content type (1)
    if (payload.length < 8) return const [];
    final encoding = payload[0];
    final timeFormat = payload[4]; // 2 = milliseconds
    if (timeFormat != 2) return const [];
    final descEnd = _findStringTerminator(payload, 6, encoding);
    if (descEnd < 0) return const [];

    var pos = descEnd + _terminatorWidth(encoding);
    final lines = <LrcLine>[];
    final termWidth = _terminatorWidth(encoding);

    while (pos < payload.length && lines.length < 2000) {
      final textEnd = _findStringTerminator(payload, pos, encoding);
      if (textEnd < 0) break;
      final tsPos = textEnd + termWidth;
      if (tsPos + 4 > payload.length) break;
      final text = _decodeId3String(
        payload.sublist(pos, textEnd),
        encoding,
      ).trim();
      final ms = _readBigEndianInt(payload, tsPos);
      if (text.isNotEmpty && ms >= 0) {
        lines.add(
          LrcLine(
            timestamp: Duration(milliseconds: ms),
            text: text,
          ),
        );
      }
      pos = tsPos + 4;
    }
    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return lines;
  }

  static (String, String)? parseTxxxFrame(Uint8List payload) {
    if (payload.length < 3) return null;
    final encoding = payload[0];
    final descEnd = _findStringTerminator(payload, 1, encoding);
    if (descEnd < 0) return null;
    final desc = _decodeId3String(payload.sublist(1, descEnd), encoding);
    final valStart = descEnd + _terminatorWidth(encoding);
    if (valStart >= payload.length) return null;
    final val = _decodeId3String(payload.sublist(valStart), encoding);
    return (desc, val);
  }

  static int _terminatorWidth(int encoding) =>
      (encoding == 1 || encoding == 2) ? 2 : 1;

  static int _findStringTerminator(Uint8List bytes, int start, int encoding) {
    if (encoding == 1 || encoding == 2) {
      for (var i = start; i + 1 < bytes.length; i += 2) {
        if (bytes[i] == 0 && bytes[i + 1] == 0) return i;
      }
      return -1;
    }
    for (var i = start; i < bytes.length; i++) {
      if (bytes[i] == 0) return i;
    }
    return -1;
  }

  static String _decodeId3String(Uint8List data, int encoding) {
    if (data.isEmpty) return '';
    switch (encoding) {
      case 0: // ISO-8859-1
        return latin1.decode(data, allowInvalid: true).replaceAll('\u0000', '');
      case 1: // UTF-16 with BOM
        return _decodeUtf16(data, defaultBigEndian: false);
      case 2: // UTF-16BE without BOM
        return _decodeUtf16(data, defaultBigEndian: true);
      case 3: // UTF-8
      default:
        return utf8.decode(data, allowMalformed: true).replaceAll('\u0000', '');
    }
  }

  static String _decodeUtf16(Uint8List data, {required bool defaultBigEndian}) {
    var offset = 0;
    var bigEndian = defaultBigEndian;
    if (data.length >= 2) {
      if (data[0] == 0xFE && data[1] == 0xFF) {
        bigEndian = true;
        offset = 2;
      } else if (data[0] == 0xFF && data[1] == 0xFE) {
        bigEndian = false;
        offset = 2;
      }
    }
    final codeUnits = <int>[];
    for (var i = offset; i + 1 < data.length; i += 2) {
      final unit = bigEndian
          ? ((data[i] << 8) | data[i + 1])
          : (data[i] | (data[i + 1] << 8));
      if (unit != 0) codeUnits.add(unit);
    }
    return String.fromCharCodes(codeUnits);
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

  static int _readSyncSafeInt(Uint8List bytes, int offset) =>
      ((bytes[offset] & 0x7F) << 21) |
      ((bytes[offset + 1] & 0x7F) << 14) |
      ((bytes[offset + 2] & 0x7F) << 7) |
      (bytes[offset + 3] & 0x7F);

  static int _readBigEndianInt(Uint8List bytes, int offset) =>
      (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];
}
