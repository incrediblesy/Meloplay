import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/metadata/data/metadata_byte_source.dart';
import 'package:meloplay/src/features/metadata/data/metadata_models.dart';
import 'package:meloplay/src/features/metadata/data/vorbis_comment_parser.dart';
import 'package:meloplay/src/features/metadata/data/mp4_metadata_parser.dart';
import 'package:meloplay/src/features/metadata/data/id3_metadata_parser.dart';

export 'package:meloplay/src/features/metadata/data/metadata_models.dart';

/// Strictly bounded, seek-based, read-only embedded metadata reader supporting:
/// - MP3 (ID3v2.3 / ID3v2.4 `USLT`, `SYLT`, and `TXXX` ReplayGain frames)
/// - FLAC (Vorbis Comment metadata block)
/// - OGG Vorbis / Opus (Vorbis Comment header)
/// - M4A / MP4 (`moov -> udta -> meta -> ilst -> ©lyr` and `----` ReplayGain)
class AudioMetadataReader {
  static const int maxHeaderBytes = 1024 * 1024; // 1 MiB
  static const int maxTotalBytesRead = metadataReadBudgetBytes;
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
        final source = FileSeekableByteSource(raf, length);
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
        return VorbisCommentParser.parseOgg(bytes);
      }
      if (magic[4] == 0x66 &&
          magic[5] == 0x74 &&
          magic[6] == 0x79 &&
          magic[7] == 0x70) {
        return await Mp4MetadataParser.parseFromSource(source);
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
        return Id3MetadataParser.parse(bytes);
      }
      if (bytes[0] == 0x66 &&
          bytes[1] == 0x4C &&
          bytes[2] == 0x61 &&
          bytes[3] == 0x43) {
        return VorbisCommentParser.parseFlac(bytes);
      }
      if (bytes[0] == 0x4F &&
          bytes[1] == 0x67 &&
          bytes[2] == 0x67 &&
          bytes[3] == 0x53) {
        return VorbisCommentParser.parseOgg(bytes);
      }
      if (bytes.length >= 8 &&
          bytes[4] == 0x66 &&
          bytes[5] == 0x74 &&
          bytes[6] == 0x79 &&
          bytes[7] == 0x70) {
        return Mp4MetadataParser.parse(bytes);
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
      final unsupportedFrame = major == 3
          ? (flag2 & 0xE0) != 0
          : (flag2 & 0x4F) != 0;
      if (isRelevant && !unsupportedFrame && frameSize <= maxLyricsBytes) {
        final payload = await source.readAt(pos, frameSize);
        if (payload.length == frameSize) {
          if (id == 'SYLT' && syncedLines.isEmpty) {
            syncedLines = Id3MetadataParser.parseSyltFrame(payload);
          } else if (id == 'USLT' && plainLyrics == null) {
            final text = Id3MetadataParser.parseUsltFrame(payload);
            if (text != null && text.trim().isNotEmpty) {
              final parsedLrc = LrcParser.parse(text);
              if (parsedLrc.isNotEmpty && syncedLines.isEmpty) {
                syncedLines = parsedLrc;
              } else {
                plainLyrics = text.trim();
              }
            }
          } else if (id == 'TXXX') {
            final kv = Id3MetadataParser.parseTxxxFrame(payload);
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
          return VorbisCommentParser.parseComments(payload);
        }
        break;
      }
      pos += blockLen;
      if (isLast) break;
    }
    return const AudioEmbeddedMetadata();
  }

  // ==================== MP3 ID3v2.3 / ID3v2.4 ====================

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
}
