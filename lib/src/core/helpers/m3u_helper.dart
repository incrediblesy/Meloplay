import 'dart:io';

import 'package:meloplay/src/core/media/media_library.dart';

/// Pure-Dart `.m3u` playlist encoder and parser.
class M3uHelper {
  const M3uHelper._();

  static String encode(List<SongModel> songs) {
    final buffer = StringBuffer('#EXTM3U\n');
    for (final song in songs) {
      final durationSec = ((song.duration ?? 0) / 1000).round();
      final artist = song.artist ?? 'Unknown Artist';
      buffer.writeln('#EXTINF:$durationSec,$artist - ${song.title}');
      buffer.writeln(song.data);
    }
    return buffer.toString();
  }

  static List<String> parsePaths(String content) {
    return content
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty && !line.startsWith('#'))
        .toList();
  }

  static Future<File> writeTempM3u(String playlistName, List<SongModel> songs) async {
    final safeName = playlistName
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final fileName = '${safeName.isEmpty ? 'playlist' : safeName}.m3u';
    final file = File('${Directory.systemTemp.path}/$fileName');
    return file.writeAsString(encode(songs));
  }
}
