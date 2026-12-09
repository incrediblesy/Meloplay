import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:meloplay/src/core/helpers/lrc_parser.dart';

/// Read-only embedded lyrics extracted from an audio file container.
class EmbeddedLyrics {
  const EmbeddedLyrics({this.syncedLines = const [], this.plainText});

  final List<LrcLine> syncedLines;
  final String? plainText;

  bool get hasSynced => syncedLines.isNotEmpty;
  bool get hasPlain => plainText != null && plainText!.trim().isNotEmpty;
  bool get isEmpty => !hasSynced && !hasPlain;
}

/// ReplayGain normalization mode.
enum ReplayGainMode { off, track, album }

/// Read-only ReplayGain gain/peak metadata extracted from an audio file.
class ReplayGainTags {
  const ReplayGainTags({
    this.trackGainDb,
    this.trackPeak,
    this.albumGainDb,
    this.albumPeak,
  });

  final double? trackGainDb;
  final double? trackPeak;
  final double? albumGainDb;
  final double? albumPeak;

  bool get isEmpty =>
      trackGainDb == null &&
      trackPeak == null &&
      albumGainDb == null &&
      albumPeak == null;

  /// Computes a safe linear volume scale in `[0.125, 1.0]` for [mode].
  ///
  /// Because `just_audio`'s `AudioPlayer.setVolume` is bounded to `[0.0, 1.0]`,
  /// this implements attenuation-only ReplayGain with peak clipping prevention
  /// (never amplifies above `1.0` and clamps gain to `[-18.0 dB, 0.0 dB]`).
  static double computeScale(ReplayGainTags? tags, ReplayGainMode mode) {
    if (mode == ReplayGainMode.off || tags == null || tags.isEmpty) {
      return 1.0;
    }

    final double? gainDb;
    final double? peak;
    if (mode == ReplayGainMode.album) {
      gainDb = tags.albumGainDb ?? tags.trackGainDb;
      peak = tags.albumPeak ?? tags.trackPeak;
    } else {
      gainDb = tags.trackGainDb ?? tags.albumGainDb;
      peak = tags.trackPeak ?? tags.albumPeak;
    }

    if (gainDb == null || !gainDb.isFinite) return 1.0;

    // Attenuation-only clamp: [-18 dB, 0 dB].
    final clampedDb = gainDb.clamp(-18.0, 0.0);
    var scale = math.pow(10.0, clampedDb / 20.0).toDouble();

    // Prevent clipping if peak metadata is valid and positive.
    if (peak != null && peak.isFinite && peak > 0.0 && scale * peak > 1.0) {
      scale = 1.0 / peak;
    }

    return scale.clamp(0.125, 1.0);
  }
}

/// Combined read-only embedded metadata (lyrics + ReplayGain) extracted from
/// a bounded prefix of an audio file without modifying the file.
class AudioEmbeddedMetadata {
  const AudioEmbeddedMetadata({this.lyrics, this.replayGain});

  final EmbeddedLyrics? lyrics;
  final ReplayGainTags? replayGain;
}

/// Strictly bounded, seek-based, read-only embedded metadata reader supporting:
/// - MP3 (ID3v2.3 / ID3v2.4 `USLT`, `SYLT`, and `TXXX` ReplayGain frames)
/// - FLAC (Vorbis Comment metadata block)
/// - OGG Vorbis / Opus (Vorbis Comment header)
/// - M4A / MP4 (`moov -> udta -> meta -> ilst -> ©lyr` and `----` ReplayGain)
class AudioMetadataReader {
  static const int maxHeaderBytes = 1024 * 1024; // 1 MiB
  static const int maxTotalBytesRead = 2 * 1024 * 1024; // 2 MiB read budget
  static const int maxLyricsBytes = 128 * 1024; // 128 KiB
  static const int maxMetadataPayloadBytes = 512 * 1024; // 512 KiB
  static const int maxItems = 256;
  static const int maxMp4Atoms = 512;
  static const int maxMp4Depth = 8;

  /// Reads embedded lyrics and ReplayGain tags from [filePath] safely using
  /// seek-based bounded traversal so large `mdat` or `APIC` payloads are skipped
  /// rather than loaded into RAM.
  /// Never modifies the file and never throws on unreadable/malformed files.
  static Future<AudioEmbeddedMetadata> readFromFile(String filePath) async {
    if (filePath.isEmpty) return const AudioEmbeddedMetadata();
    try {
      final file = File(filePath);
      if (!await file.exists()) return const AudioEmbeddedMetadata();
      final raf = await file.open(mode: FileMode.read);
      try {
        final length = await raf.length();
        if (length <= 12) return const AudioEmbeddedMetadata();
        final source = _RandomAccessByteSource(raf, length);
        return await readFromSource(source);
      } finally {
        await raf.close();
      }
    } catch (_) {
      return const AudioEmbeddedMetadata();
    }
  }

  /// Reads embedded metadata from a [SeekableByteSource] within the strict
  /// read budget. Exposed for instrumented unit testing of seek/budget behavior.
  @visibleForTesting
  static Future<AudioEmbeddedMetadata> readFromSource(
    SeekableByteSource source,
  ) async {
    if (source.length < 12) return const AudioEmbeddedMetadata();
    try {
      final magic = await source.readAt(0, 12);
      if (magic.length < 12) return const AudioEmbeddedMetadata();

      if (magic[0] == 0x49 && magic[1] == 0x44 && magic[2] == 0x33) {
        return await _parseId3v2FromSource(source, magic);
      }
      if (magic[0] == 0x66 &&
          magic[1] == 0x4C &&
          magic[2] == 0x61 &&
          magic[3] == 0x43) {
        return await _parseFlacFromSource(source);
      }
      if (magic[0] == 0x4F &&
          magic[1] == 0x67 &&
          magic[2] == 0x67 &&
          magic[3] == 0x53) {
        final toRead = math.min(source.length, maxHeaderBytes);
        final bytes = await source.readAt(0, toRead);
        return _parseOgg(bytes);
      }
      if (magic[4] == 0x66 &&
          magic[5] == 0x74 &&
          magic[6] == 0x79 &&
          magic[7] == 0x70) {
        return await _parseMp4FromSource(source);
      }
    } catch (_) {
      // Malformed container headers or budget exhaustion fail closed.
    }
    return const AudioEmbeddedMetadata();
  }

  /// Convenience helper for reading only embedded lyrics from [filePath].
  static Future<EmbeddedLyrics?> readLyricsFromFile(String filePath) async {
    final meta = await readFromFile(filePath);
    final lyrics = meta.lyrics;
    return (lyrics == null || lyrics.isEmpty) ? null : lyrics;
  }

  /// Convenience helper for reading only ReplayGain tags from [filePath].
  static Future<ReplayGainTags?> readReplayGainFromFile(String filePath) async {
    final meta = await readFromFile(filePath);
    final rg = meta.replayGain;
    return (rg == null || rg.isEmpty) ? null : rg;
  }

  /// Parses embedded lyrics and ReplayGain tags from raw header [bytes].
  static AudioEmbeddedMetadata parseBytes(Uint8List bytes) {
    if (bytes.length < 12) return const AudioEmbeddedMetadata();
    try {
      if (bytes[0] == 0x49 && bytes[1] == 0x44 && bytes[2] == 0x33) {
        return _parseId3v2(bytes);
      }
      if (bytes[0] == 0x66 &&
          bytes[1] == 0x4C &&
          bytes[2] == 0x61 &&
          bytes[3] == 0x43) {
        return _parseFlac(bytes);
      }
      if (bytes[0] == 0x4F &&
          bytes[1] == 0x67 &&
          bytes[2] == 0x67 &&
          bytes[3] == 0x53) {
        return _parseOgg(bytes);
      }
      if (bytes.length >= 8 &&
          bytes[4] == 0x66 &&
          bytes[5] == 0x74 &&
          bytes[6] == 0x79 &&
          bytes[7] == 0x70) {
        return _parseMp4(bytes);
      }
    } catch (_) {
      // Malformed container headers fail closed with empty metadata.
    }
    return const AudioEmbeddedMetadata();
  }

  // ==================== SEEK-BASED CONTAINER TRAVERSAL ====================

  static Future<AudioEmbeddedMetadata> _parseId3v2FromSource(
    SeekableByteSource source,
    Uint8List header,
  ) async {
    final major = header[3];
    if (major != 3 && major != 4) return const AudioEmbeddedMetadata();
    final flags = header[5];
    final unsync = (flags & 0x80) != 0;
    if (unsync) return const AudioEmbeddedMetadata();

    final tagSize = _readSyncSafeInt(header, 6);
    if (tagSize <= 0) return const AudioEmbeddedMetadata();
    final tagEnd = math.min(source.length, 10 + tagSize);

    var pos = 10;
    if ((flags & 0x40) != 0) {
      if (pos + 4 > tagEnd) return const AudioEmbeddedMetadata();
      final extBytes = await source.readAt(pos, 4);
      if (extBytes.length < 4) return const AudioEmbeddedMetadata();
      final extSize = major == 4
          ? _readSyncSafeInt(extBytes, 0)
          : _readBigEndianInt(extBytes, 0);
      if (extSize <= 0) return const AudioEmbeddedMetadata();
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
      final frameHeader = await source.readAt(pos, 10);
      if (frameHeader.length < 10 || frameHeader[0] == 0) break;
      final id = String.fromCharCodes(frameHeader.sublist(0, 4));
      final frameSize = major == 4
          ? _readSyncSafeInt(frameHeader, 4)
          : _readBigEndianInt(frameHeader, 4);
      final flag2 = frameHeader[9];
      pos += 10;
      if (frameSize <= 0 || pos + frameSize > tagEnd) break;
      frameCount++;

      // Skip compressed/encrypted/unsynchronized or large non-text frames
      // (such as APIC artwork) by advancing pos without reading payload.
      final isRelevant = id == 'SYLT' || id == 'USLT' || id == 'TXXX';
      if (isRelevant && (flag2 & 0x0E) == 0 && frameSize <= maxLyricsBytes) {
        final payload = await source.readAt(pos, frameSize);
        if (payload.length == frameSize) {
          if (id == 'SYLT' && syncedLines.isEmpty) {
            syncedLines = _parseSyltFrame(payload);
          } else if (id == 'USLT' && plainLyrics == null) {
            final text = _parseUsltFrame(payload);
            if (text != null && text.trim().isNotEmpty) {
              final parsedLrc = LrcParser.parse(text);
              if (parsedLrc.isNotEmpty && syncedLines.isEmpty) {
                syncedLines = parsedLrc;
              } else {
                plainLyrics = text.trim();
              }
            }
          } else if (id == 'TXXX') {
            final kv = _parseTxxxFrame(payload);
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

  static Future<AudioEmbeddedMetadata> _parseFlacFromSource(
    SeekableByteSource source,
  ) async {
    var pos = 4;
    var blockCount = 0;
    while (pos + 4 <= source.length && blockCount < 64) {
      final header = await source.readAt(pos, 4);
      if (header.length < 4) break;
      final isLast = (header[0] & 0x80) != 0;
      final blockType = header[0] & 0x7F;
      final blockLen = (header[1] << 16) | (header[2] << 8) | header[3];
      pos += 4;
      if (blockLen < 0 || pos + blockLen > source.length) break;
      blockCount++;

      if (blockType == 4 && blockLen <= maxMetadataPayloadBytes) {
        final payload = await source.readAt(pos, blockLen);
        if (payload.length == blockLen) {
          return _parseVorbisComments(payload);
        }
        break;
      }
      pos += blockLen;
      if (isLast) break;
    }
    return const AudioEmbeddedMetadata();
  }

  static Future<AudioEmbeddedMetadata> _parseMp4FromSource(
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
    if (ilstLen <= 0 || ilstLen > maxMetadataPayloadBytes) {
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
    if (depth > maxMp4Depth) return null;
    var pos = start;
    while (pos + 8 <= end && budget.count < maxMp4Atoms) {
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

  // ==================== MP3 ID3v2.3 / ID3v2.4 ====================

  static AudioEmbeddedMetadata _parseId3v2(Uint8List bytes) {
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

      // Skip compressed/encrypted/unsynchronized frames.
      if ((flag2 & 0x0E) == 0 && frameSize <= maxLyricsBytes) {
        final payload = bytes.sublist(pos, pos + frameSize);
        if (id == 'SYLT' && syncedLines.isEmpty) {
          syncedLines = _parseSyltFrame(payload);
        } else if (id == 'USLT' && plainLyrics == null) {
          final text = _parseUsltFrame(payload);
          if (text != null && text.trim().isNotEmpty) {
            final parsedLrc = LrcParser.parse(text);
            if (parsedLrc.isNotEmpty && syncedLines.isEmpty) {
              syncedLines = parsedLrc;
            } else {
              plainLyrics = text.trim();
            }
          }
        } else if (id == 'TXXX') {
          final kv = _parseTxxxFrame(payload);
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

  static String? _parseUsltFrame(Uint8List payload) {
    if (payload.length < 5) return null;
    final encoding = payload[0];
    // Skip encoding (1 byte) + language (3 bytes).
    final descEnd = _findStringTerminator(payload, 4, encoding);
    if (descEnd < 0) return null;
    final textStart = descEnd + _terminatorWidth(encoding);
    if (textStart >= payload.length) return null;
    return _decodeId3String(payload.sublist(textStart), encoding);
  }

  static List<LrcLine> _parseSyltFrame(Uint8List payload) {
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

  static (String, String)? _parseTxxxFrame(Uint8List payload) {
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

  // ==================== FLAC & OGG VORBIS / OPUS ====================

  static AudioEmbeddedMetadata _parseFlac(Uint8List bytes) {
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
        // VORBIS_COMMENT block
        return _parseVorbisComments(bytes.sublist(pos, pos + blockLen));
      }
      pos += blockLen;
      if (isLast) break;
    }
    return const AudioEmbeddedMetadata();
  }

  static AudioEmbeddedMetadata _parseOgg(Uint8List bytes) {
    // Scan the bounded prefix for Vorbis ("\x03vorbis") or Opus ("OpusTags")
    // comment packet markers.
    final opusIdx = _indexOfAscii(bytes, 'OpusTags');
    if (opusIdx >= 0 && opusIdx + 8 < bytes.length) {
      return _parseVorbisComments(bytes.sublist(opusIdx + 8));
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
      return _parseVorbisComments(bytes.sublist(vorbisIdx + 7));
    }
    return const AudioEmbeddedMetadata();
  }

  static AudioEmbeddedMetadata _parseVorbisComments(Uint8List data) {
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

  // ==================== M4A / MP4 ====================

  static AudioEmbeddedMetadata _parseMp4(Uint8List bytes) {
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

  static String? _extractMp4DataText(Uint8List bytes, int start, int end) {
    var pos = start;
    while (pos + 8 <= end) {
      final size = _readBigEndianInt(bytes, pos);
      if (size < 8 || pos + size > end) break;
      final type = String.fromCharCodes(bytes.sublist(pos + 4, pos + 8));
      if (type == 'data' && size > 16 && size - 16 <= maxLyricsBytes) {
        return utf8.decode(
          bytes.sublist(pos + 16, pos + size),
          allowMalformed: true,
        );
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

  // ==================== SHARED HELPERS ====================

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
    final rg =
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
    return AudioEmbeddedMetadata(lyrics: lyrics, replayGain: rg);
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

  static int _readSyncSafeInt(Uint8List b, int offset) =>
      ((b[offset] & 0x7F) << 21) |
      ((b[offset + 1] & 0x7F) << 14) |
      ((b[offset + 2] & 0x7F) << 7) |
      (b[offset + 3] & 0x7F);

  static int _readBigEndianInt(Uint8List b, int offset) =>
      (b[offset] << 24) |
      (b[offset + 1] << 16) |
      (b[offset + 2] << 8) |
      b[offset + 3];

  static int _readUint32BigEndian(Uint8List b, int offset) =>
      ((b[offset] & 0xFF) << 24) |
      ((b[offset + 1] & 0xFF) << 16) |
      ((b[offset + 2] & 0xFF) << 8) |
      (b[offset + 3] & 0xFF);

  static int? _readUint64BigEndian(Uint8List b, int offset) {
    final hi = _readUint32BigEndian(b, offset);
    final lo = _readUint32BigEndian(b, offset + 4);
    // Reject sizes that would overflow signed 63-bit Dart ints or exceed 16 GiB.
    if (hi > 3) return null;
    return (hi * 0x100000000) + lo;
  }

  static int _readLittleEndianInt(Uint8List b, int offset) =>
      b[offset] |
      (b[offset + 1] << 8) |
      (b[offset + 2] << 16) |
      (b[offset + 3] << 24);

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

class _AtomBudgetCounter {
  int count = 0;
}

/// Abstract bounded seekable byte source used by [AudioMetadataReader].
abstract class SeekableByteSource {
  int get length;
  int get bytesRead;
  Future<Uint8List> readAt(int offset, int count);
}

class _RandomAccessByteSource implements SeekableByteSource {
  _RandomAccessByteSource(this._raf, this.length);

  final RandomAccessFile _raf;
  @override
  final int length;
  int _bytesRead = 0;

  @override
  int get bytesRead => _bytesRead;

  @override
  Future<Uint8List> readAt(int offset, int count) async {
    if (offset < 0 || count <= 0 || offset >= length) {
      return Uint8List(0);
    }
    final clamped = math.min(count, length - offset);
    if (_bytesRead + clamped > AudioMetadataReader.maxTotalBytesRead) {
      throw const FormatException('Metadata read budget exceeded');
    }
    await _raf.setPosition(offset);
    final data = await _raf.read(clamped);
    _bytesRead += data.length;
    return data;
  }
}

/// In-memory [SeekableByteSource] for instrumented unit tests.
@visibleForTesting
class InMemoryByteSource implements SeekableByteSource {
  InMemoryByteSource(this._bytes);

  final Uint8List _bytes;
  int _bytesRead = 0;

  @override
  int get length => _bytes.length;

  @override
  int get bytesRead => _bytesRead;

  @override
  Future<Uint8List> readAt(int offset, int count) async {
    if (offset < 0 || count <= 0 || offset >= _bytes.length) {
      return Uint8List(0);
    }
    final clamped = math.min(count, _bytes.length - offset);
    if (_bytesRead + clamped > AudioMetadataReader.maxTotalBytesRead) {
      throw const FormatException('Metadata read budget exceeded');
    }
    _bytesRead += clamped;
    return Uint8List.sublistView(_bytes, offset, offset + clamped);
  }
}
