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

  /// Matches M3U track paths against [librarySongs] by exact path first, then
  /// by filename only when the filename is unambiguous in the library.
  static List<SongModel> matchLibrarySongs(
    List<String> paths,
    List<SongModel> librarySongs,
  ) {
    final byFullPath = <String, SongModel>{
      for (final song in librarySongs) song.data: song,
    };
    final byFileName = <String, List<SongModel>>{};
    for (final song in librarySongs) {
      final fileName = _baseNameLower(song.data);
      byFileName.putIfAbsent(fileName, () => []).add(song);
    }

    final matched = <SongModel>[];
    for (final path in paths) {
      final exact = byFullPath[path];
      if (exact != null) {
        matched.add(exact);
        continue;
      }
      final candidates = byFileName[_baseNameLower(path)];
      if (candidates != null && candidates.length == 1) {
        matched.add(candidates.first);
      }
    }
    return matched;
  }

  static String _baseNameLower(String path) =>
      path.split(RegExp(r'[/\\]')).last.toLowerCase();

  static Future<File> writeTempM3u(
    String playlistName,
    List<SongModel> songs,
  ) async {
    final safeName = playlistName
        .replaceAll(RegExp(r'[^\w\s-]'), '')
        .trim()
        .replaceAll(RegExp(r'\s+'), '_');
    final fileName = '${safeName.isEmpty ? 'playlist' : safeName}.m3u';
    final file = File('${Directory.systemTemp.path}/$fileName');
    return file.writeAsString(encode(songs));
  }
}
