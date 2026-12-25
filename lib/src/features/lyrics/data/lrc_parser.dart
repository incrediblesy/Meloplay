import 'dart:convert';
import 'dart:io';

class LrcLine {
  const LrcLine({required this.timestamp, required this.text});

  final Duration timestamp;
  final String text;
}

/// Thrown when an explicitly imported `.lrc` file or text exceeds safety
/// limits or cannot be decoded as valid UTF-8.
class LrcImportException implements Exception {
  const LrcImportException(this.reason);

  final String reason;

  @override
  String toString() => 'LrcImportException: $reason';
}

/// Pure-Dart, strictly bounded parser for standard `.lrc` synced lyric files.
class LrcParser {
  const LrcParser._();

  /// Maximum external/imported lyric file size in bytes (256 KiB).
  static const int maxLyricsBytes = 256 * 1024;

  /// Maximum decoded character count accepted for lyric text.
  static const int maxDecodedChars = 256 * 1024;

  /// Maximum logical timestamp entries produced by a single parse.
  static const int maxTimestampEntries = 10000;

  /// Maximum raw lines inspected during a single parse.
  static const int maxLines = 10000;

  /// Maximum characters accepted on a single line (16 KiB).
  static const int maxLineLength = 16 * 1024;

  /// Maximum timestamps allowed on a single line.
  static const int maxTimestampsPerLine = 32;

  /// Maximum magnitude for `[offset:...]` tag in milliseconds (±10 minutes).
  static const int maxTagOffsetMs = 600000;

  static final RegExp _tagRegex = RegExp(
    r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]',
  );
  static final RegExp _offsetRegex = RegExp(
    r'^\s*\[offset:\s*([+-]?\d+)\s*\]\s*$',
    caseSensitive: false,
  );

  /// Parses raw `.lrc` text into chronologically sorted [LrcLine] entries,
  /// enforcing bounded line/timestamp/character limits and applying any
  /// `[offset:...]` metadata tag once (positive offset shifts lyrics earlier).
  static List<LrcLine> parse(String content) {
    if (content.isEmpty) return const [];
    final bounded = content.length > maxDecodedChars
        ? content.substring(0, maxDecodedChars)
        : content;
    final clean = bounded.startsWith('\uFEFF') ? bounded.substring(1) : bounded;

    var tagOffsetMs = 0;
    final rawEntries = <({Duration timestamp, String text})>[];
    var lineCount = 0;

    for (final rawLine in clean.split(RegExp(r'\r?\n'))) {
      if (lineCount >= maxLines || rawEntries.length >= maxTimestampEntries) {
        break;
      }
      lineCount++;
      if (rawLine.length > maxLineLength) continue;

      final offsetMatch = _offsetRegex.firstMatch(rawLine);
      if (offsetMatch != null) {
        final parsedOffset = int.tryParse(offsetMatch.group(1) ?? '');
        if (parsedOffset != null) {
          tagOffsetMs = parsedOffset.clamp(-maxTagOffsetMs, maxTagOffsetMs);
        }
        continue;
      }

      final matches = _tagRegex
          .allMatches(rawLine)
          .take(maxTimestampsPerLine)
          .toList();
      if (matches.isEmpty) continue;

      final text = rawLine.replaceAll(_tagRegex, '').trim();
      if (text.isEmpty) continue;

      for (final match in matches) {
        if (rawEntries.length >= maxTimestampEntries) break;
        final minutes = int.tryParse(match.group(1) ?? '') ?? 0;
        final seconds = int.tryParse(match.group(2) ?? '') ?? 0;
        if (seconds >= 60) continue;
        final fracRaw = match.group(3) ?? '0';
        final millis = switch (fracRaw.length) {
          1 => (int.tryParse(fracRaw) ?? 0) * 100,
          2 => (int.tryParse(fracRaw) ?? 0) * 10,
          _ => int.tryParse(fracRaw.substring(0, 3)) ?? 0,
        };
        rawEntries.add((
          timestamp: Duration(
            minutes: minutes,
            seconds: seconds,
            milliseconds: millis,
          ),
          text: text,
        ));
      }
    }

    if (rawEntries.isEmpty) return const [];

    final result = <LrcLine>[];
    for (final entry in rawEntries) {
      final adjustedMs = entry.timestamp.inMilliseconds - tagOffsetMs;
      result.add(
        LrcLine(
          timestamp: Duration(milliseconds: adjustedMs < 0 ? 0 : adjustedMs),
          text: entry.text,
        ),
      );
    }

    result.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return result;
  }

  /// Validates and reads an explicitly imported lyric file within
  /// [maxLyricsBytes] and valid UTF-8 encoding. Throws [LrcImportException] on
  /// oversized or invalid files.
  static Future<String> readBoundedImportFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const LrcImportException('File not found');
    }
    final statLen = await file.length();
    if (statLen > maxLyricsBytes) {
      throw const LrcImportException('Lyrics file exceeds 256 KiB limit');
    }

    final bytes = <int>[];
    await for (final chunk in file.openRead(0, maxLyricsBytes + 1)) {
      bytes.addAll(chunk);
      if (bytes.length > maxLyricsBytes) {
        throw const LrcImportException('Lyrics file exceeds 256 KiB limit');
      }
    }

    try {
      var text = utf8.decode(bytes, allowMalformed: false);
      if (text.startsWith('\uFEFF')) {
        text = text.substring(1);
      }
      if (text.length > maxDecodedChars) {
        throw const LrcImportException(
          'Lyrics content exceeds character limit',
        );
      }
      return text;
    } on FormatException {
      throw const LrcImportException('Invalid UTF-8 lyrics encoding');
    }
  }

  /// Returns the index of the active lyric line for [position], or `-1` if before first line.
  static int activeLineIndex(List<LrcLine> lines, Duration position) {
    if (lines.isEmpty) return -1;
    int low = 0;
    int high = lines.length - 1;
    int active = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (lines[mid].timestamp <= position) {
        active = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return active;
  }

  /// Loads a sidecar `.lrc` file located next to [audioFilePath] (e.g. `song.mp3` -> `song.lrc`),
  /// enforcing [maxLyricsBytes] before reading. Fails closed with an empty list
  /// on missing, oversized, or unreadable files.
  static Future<List<LrcLine>> loadSidecar(String audioFilePath) async {
    try {
      if (audioFilePath.isEmpty) return const [];
      final normalized = audioFilePath.replaceAll('\\', '/');
      final slash = normalized.lastIndexOf('/');
      final dir = slash >= 0 ? normalized.substring(0, slash + 1) : '';
      final baseName = slash >= 0
          ? normalized.substring(slash + 1)
          : normalized;
      final dotIndex = baseName.lastIndexOf('.');
      final stem = dotIndex > 0 ? baseName.substring(0, dotIndex) : baseName;
      final lrcFile = File('$dir$stem.lrc');
      if (!await lrcFile.exists()) return const [];
      final content = await readBoundedImportFile(lrcFile.path);
      return parse(content);
    } catch (_) {
      return const [];
    }
  }
}
