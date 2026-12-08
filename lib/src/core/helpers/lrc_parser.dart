import 'dart:io';

class LrcLine {
  const LrcLine({required this.timestamp, required this.text});

  final Duration timestamp;
  final String text;
}

/// Pure-Dart parser for standard `.lrc` synced lyric files.
class LrcParser {
  const LrcParser._();

  static final RegExp _tagRegex = RegExp(
    r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]',
  );

  /// Parses raw `.lrc` text into chronologically sorted [LrcLine] entries.
  static List<LrcLine> parse(String content) {
    final result = <LrcLine>[];
    for (final rawLine in content.split(RegExp(r'\r?\n'))) {
      final matches = _tagRegex.allMatches(rawLine).toList();
      if (matches.isEmpty) continue;

      final text = rawLine.replaceAll(_tagRegex, '').trim();
      if (text.isEmpty) continue;

      for (final match in matches) {
        final minutes = int.tryParse(match.group(1) ?? '') ?? 0;
        final seconds = int.tryParse(match.group(2) ?? '') ?? 0;
        final fracRaw = match.group(3) ?? '0';
        final millis = switch (fracRaw.length) {
          1 => (int.tryParse(fracRaw) ?? 0) * 100,
          2 => (int.tryParse(fracRaw) ?? 0) * 10,
          _ => int.tryParse(fracRaw.substring(0, 3)) ?? 0,
        };
        result.add(
          LrcLine(
            timestamp: Duration(
              minutes: minutes,
              seconds: seconds,
              milliseconds: millis,
            ),
            text: text,
          ),
        );
      }
    }

    result.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return result;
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

  /// Loads a sidecar `.lrc` file located next to [audioFilePath] (e.g. `song.mp3` -> `song.lrc`).
  static Future<List<LrcLine>> loadSidecar(String audioFilePath) async {
    try {
      final dotIndex = audioFilePath.lastIndexOf('.');
      final basePath = dotIndex > 0
          ? audioFilePath.substring(0, dotIndex)
          : audioFilePath;
      final lrcFile = File('$basePath.lrc');
      if (!await lrcFile.exists()) return const [];
      final content = await lrcFile.readAsString();
      return parse(content);
    } catch (_) {
      return const [];
    }
  }
}
