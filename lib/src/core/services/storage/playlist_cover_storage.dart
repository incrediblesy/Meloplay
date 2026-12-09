import 'dart:io';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';

/// Manages app-owned persistent playlist cover images so user-selected covers
/// remain readable across restarts without relying on temporary URI grants
/// and without modifying original user files.
class PlaylistCoverStorage {
  const PlaylistCoverStorage._();

  static const int maxCoverBytes = 5 * 1024 * 1024; // 5 MiB

  /// Validates and copies [sourcePath] into app-owned support storage,
  /// returning the persistent destination path or `null` if invalid.
  static Future<String?> importCoverFile(String sourcePath) async {
    if (sourcePath.isEmpty) return null;
    final src = File(sourcePath);
    if (!await src.exists()) return null;
    final len = await src.length();
    if (len <= 12 || len > maxCoverBytes) return null;

    final bytes = await src.readAsBytes();
    final ext = _detectImageExtension(bytes);
    if (ext == null) return null;

    final dir = await _coversDirectory();
    final dest = File(
      '${dir.path}/cover_${DateTime.now().microsecondsSinceEpoch}.$ext',
    );
    await dest.writeAsBytes(bytes, flush: true);
    return dest.path;
  }

  /// Deletes [coverPath] only if it resides in the app-owned covers directory
  /// and is not referenced by any remaining playlist.
  static Future<void> deleteIfUnreferenced(
    String? coverPath, {
    required Iterable<String?> activeCoverPaths,
  }) async {
    if (coverPath == null || coverPath.isEmpty) return;
    if (activeCoverPaths.contains(coverPath)) return;
    try {
      final dir = await _coversDirectory();
      final normalizedDir = dir.path.replaceAll('\\', '/');
      final normalizedPath = coverPath.replaceAll('\\', '/');
      if (!normalizedPath.startsWith(normalizedDir)) return;
      final file = File(coverPath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  static Future<Directory> _coversDirectory() async {
    String basePath = Directory.systemTemp.path;
    if (Hive.isBoxOpen(HiveBox.playlistsBox)) {
      final boxPath = Hive.box<dynamic>(HiveBox.playlistsBox).path;
      if (boxPath != null && boxPath.isNotEmpty) {
        basePath = File(boxPath).parent.path;
      }
    }
    final dir = Directory('$basePath/playlist_covers');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String? _detectImageExtension(List<int> bytes) {
    if (bytes.length < 12) return null;
    // JPEG
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      return 'jpg';
    }
    // PNG
    if (bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'png';
    }
    // WebP (RIFF....WEBP)
    if (bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'webp';
    }
    return null;
  }
}
