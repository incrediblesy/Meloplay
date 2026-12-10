import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/metadata/data/metadata_models.dart';

/// Parses FLAC, Vorbis, and Opus comment blocks for lyrics and ReplayGain.
///
/// The parser accepts only already-bounded byte payloads; container traversal
/// and read budgets remain owned by [AudioMetadataReader].
class VorbisCommentParser {
  VorbisCommentParser._();

  static const int maxItems = 256;
  static const int maxLyricsBytes = 128 * 1024;

  static AudioEmbeddedMetadata parseFlac(Uint8List bytes) {
    var pos = 4;
    var blockCount = 0;
    while (pos + 4 <= bytes.length && blockCount < 64) {
      final header = bytes[pos];
      final isLast = (header & 0x80) != 0;
      final blockType = header & 0x7F;
      final blockLen =
          (bytes[pos + 1] << 16) | (bytes[pos + 2] << 8) | bytes[pos + 3];
      pos += 4;
      if (blockLen < 0 || pos + blockLen > bytes.length) break;
      blockCount++;

      if (blockType == 4) {
        return parseComments(bytes.sublist(pos, pos + blockLen));
      }
      pos += blockLen;
      if (isLast) break;
    }
    return const AudioEmbeddedMetadata();
  }

  static AudioEmbeddedMetadata parseOgg(Uint8List bytes) {
    final opusIdx = _indexOfAscii(bytes, 'OpusTags');
    if (opusIdx >= 0 && opusIdx + 8 < bytes.length) {
      return parseComments(bytes.sublist(opusIdx + 8));
    }
    final vorbisIdx = _indexOfBytes(bytes, const [
      0x03,
      0x76,
      0x6F,
      0x72,
      0x62,
      0x69,
      0x73,
    ]);
    if (vorbisIdx >= 0 && vorbisIdx + 7 < bytes.length) {
      return parseComments(bytes.sublist(vorbisIdx + 7));
    }
    return const AudioEmbeddedMetadata();
  }

  static AudioEmbeddedMetadata parseComments(Uint8List data) {
    if (data.length < 8) return const AudioEmbeddedMetadata();
    final vendorLen = _readLittleEndianInt(data, 0);
    if (vendorLen < 0 || 4 + vendorLen + 4 > data.length) {
      return const AudioEmbeddedMetadata();
    }
    var pos = 4 + vendorLen;
    final commentCount = math.min(_readLittleEndianInt(data, pos), maxItems);
    pos += 4;
    if (commentCount <= 0) return const AudioEmbeddedMetadata();

    List<LrcLine> syncedLines = const [];
    String? plainLyrics;
    double? trackGain;
    double? trackPeak;
    double? albumGain;
    double? albumPeak;

    for (var i = 0; i < commentCount; i++) {
      if (pos + 4 > data.length) break;
      final len = _readLittleEndianInt(data, pos);
      pos += 4;
      if (len <= 0 || pos + len > data.length) break;
      if (len <= maxLyricsBytes) {
        final comment = utf8.decode(
          data.sublist(pos, pos + len),
          allowMalformed: true,
        );
        final eq = comment.indexOf('=');
        if (eq > 0) {
          final key = comment.substring(0, eq).trim().toUpperCase();
          final value = comment.substring(eq + 1);
          if (key == 'SYNCEDLYRICS' ||
              key == 'LYRICS' ||
              key == 'UNSYNCEDLYRICS') {
            final parsed = LrcParser.parse(value);
            if (parsed.isNotEmpty && syncedLines.isEmpty) {
              syncedLines = parsed;
            } else if (plainLyrics == null && value.trim().isNotEmpty) {
              plainLyrics = value.trim();
            }
          } else if (key == 'REPLAYGAIN_TRACK_GAIN') {
            trackGain ??= _parseGainDb(value);
          } else if (key == 'REPLAYGAIN_TRACK_PEAK') {
            trackPeak ??= _parsePeak(value);
          } else if (key == 'REPLAYGAIN_ALBUM_GAIN') {
            albumGain ??= _parseGainDb(value);
          } else if (key == 'REPLAYGAIN_ALBUM_PEAK') {
            albumPeak ??= _parsePeak(value);
          } else if (key == 'R128_TRACK_GAIN') {
            final q78 = int.tryParse(value.trim());
            if (q78 != null) trackGain ??= q78 / 256.0;
          } else if (key == 'R128_ALBUM_GAIN') {
            final q78 = int.tryParse(value.trim());
            if (q78 != null) albumGain ??= q78 / 256.0;
          }
        }
      }
      pos += len;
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

  static AudioEmbeddedMetadata _buildMetadata({
    required List<LrcLine> syncedLines,
    required String? plainLyrics,
    required double? trackGain,
    required double? trackPeak,
    required double? albumGain,
    required double? albumPeak,
  }) {
    final lyrics =
        (syncedLines.isNotEmpty ||
            (plainLyrics != null && plainLyrics.isNotEmpty))
        ? EmbeddedLyrics(syncedLines: syncedLines, plainText: plainLyrics)
        : null;
    final replayGain =
        (trackGain != null ||
            trackPeak != null ||
            albumGain != null ||
            albumPeak != null)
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

  static int _readLittleEndianInt(Uint8List bytes, int offset) =>
      bytes[offset] |
      (bytes[offset + 1] << 8) |
      (bytes[offset + 2] << 16) |
      (bytes[offset + 3] << 24);

  static int _indexOfAscii(Uint8List bytes, String needle) =>
      _indexOfBytes(bytes, needle.codeUnits);

  static int _indexOfBytes(Uint8List haystack, List<int> needle) {
    if (needle.isEmpty || haystack.length < needle.length) return -1;
    final limit = haystack.length - needle.length;
    for (var i = 0; i <= limit; i++) {
      var match = true;
      for (var j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          match = false;
          break;
        }
      }
      if (match) return i;
    }
    return -1;
  }
}
