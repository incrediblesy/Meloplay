import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';

/// Manages app-owned persistent playlist cover images so user-selected covers
/// remain readable across restarts without relying on temporary URI grants,
/// without modifying or deleting original user files, and with strict
/// canonical path containment and bounded image dimension validation.
class PlaylistCoverStorage {
  const PlaylistCoverStorage._();

  static const int maxCoverBytes = 5 * 1024 * 1024; // 5 MiB
  static const int maxDimension = 4096;
  static const int maxPixels = 4096 * 4096; // 16 MP

  static int _nonceCounter = 0;
  static final Random _random = Random.secure();

  @visibleForTesting
  static Directory? testBaseDirectoryOverride;

  /// Validates [sourcePath] (magic bytes, byte size, and bounded pixel
  /// dimensions) and copies it atomically into app-owned persistent storage,
  /// returning the persistent destination path or `null` if invalid or
  /// persistent storage is unavailable. Never modifies or deletes [sourcePath].
  static Future<String?> importCoverFile(String sourcePath) async {
    if (sourcePath.isEmpty) return null;
    final src = File(sourcePath);
    if (!await src.exists()) return null;

    final stat = await src.stat();
    if (stat.type != FileSystemEntityType.file) return null;
    if (stat.size <= 12 || stat.size > maxCoverBytes) return null;

    return importCoverBytes(await src.readAsBytes());
  }

  static Future<String?> importCoverBytes(
    Uint8List bytes, {
    Future<void> Function(String path)? beforeWrite,
  }) async {
    if (bytes.length > maxCoverBytes) return null;
    final inspected = inspectImageBytes(bytes);
    if (inspected == null ||
        !_validDimensions(inspected.width, inspected.height)) {
      return null;
    }

    // Bounded decode verification rejects truncated or corrupted compressed
    // pixel streams while capping decoded memory to a tiny thumbnail.
    if (!await _verifyBoundedDecode(bytes)) {
      return null;
    }
    return writeValidatedCover(bytes, beforeWrite: beforeWrite);
  }

  static Future<bool> validateCoverBytes(Uint8List bytes) async =>
      hasValidImageBounds(bytes) && await _verifyBoundedDecode(bytes);

  /// Writes bytes already validated by [validateCoverBytes].
  static Future<String?> writeValidatedCover(
    Uint8List bytes, {
    Future<void> Function(String path)? beforeWrite,
  }) async {
    if (bytes.length > maxCoverBytes) return null;
    final image = inspectImageBytes(bytes);
    if (image == null || !_validDimensions(image.width, image.height)) {
      return null;
    }
    if (!await _verifyBoundedDecode(bytes)) return null;
    final dir = await _coversDirectory();
    if (dir == null) return null;

    final fileName = _uniqueFileName(image.ext);
    final dest = File('${dir.path}${Platform.pathSeparator}$fileName');
    final tmp = File('${dest.path}.tmp');
    await beforeWrite?.call(dest.path);
    try {
      await tmp.writeAsBytes(bytes, flush: true);
      await tmp.rename(dest.path);
      return dest.path;
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'PlaylistCoverWrite',
        ),
      );
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (deleteError, deleteStack) {
        unawaited(
          ErrorLogger.instance.recordError(
            deleteError,
            deleteStack,
            context: 'PlaylistCoverCleanup',
          ),
        );
      }
      return null;
    }
  }

  static bool hasValidImageBounds(Uint8List bytes) {
    if (bytes.length > maxCoverBytes) return false;
    final image = inspectImageBytes(bytes);
    return image != null && _validDimensions(image.width, image.height);
  }

  static bool _validDimensions(int width, int height) =>
      width > 0 &&
      height > 0 &&
      width <= maxDimension &&
      height <= maxDimension &&
      width * height <= maxPixels;

  static Future<Uint8List?> readManagedCover(String? path) async {
    if (path == null || !await isManagedCoverPath(path)) return null;
    final file = File(path);
    if (await file.length() > maxCoverBytes) return null;
    final bytes = await file.readAsBytes();
    return bytes.length <= maxCoverBytes ? bytes : null;
  }

  /// Deletes [coverPath] ONLY if:
  /// 1. It is not a symbolic link.
  /// 2. Its canonicalized path is strictly a direct child inside the
  ///    canonicalized app-owned `playlist_covers` directory.
  /// 3. Its canonicalized path is not referenced by any entry in
  ///    [activeCoverPaths].
  ///
  /// Never deletes original user files outside app-owned cover storage.
  static Future<bool> deleteIfUnreferenced(
    String? coverPath, {
    required Iterable<String?> activeCoverPaths,
  }) async {
    if (coverPath == null || coverPath.isEmpty) return false;
    try {
      final dir = await _coversDirectory();
      if (dir == null) return false;

      // Reject symlinks explicitly before resolving.
      if (await FileSystemEntity.isLink(coverPath)) return false;

      final file = File(coverPath);
      if (!await file.exists()) return false;

      final canonicalDir = _normalizePath(await dir.resolveSymbolicLinks());
      final canonicalFile = _normalizePath(await file.resolveSymbolicLinks());
      final canonicalParent = _normalizePath(
        await file.parent.resolveSymbolicLinks(),
      );

      final dirPrefix = canonicalDir.endsWith('/')
          ? canonicalDir
          : '$canonicalDir/';
      if (!canonicalFile.startsWith(dirPrefix) ||
          canonicalParent != canonicalDir) {
        return false;
      }

      // Check active references using canonicalized paths so aliases/slashes
      // can never cause premature deletion of an in-use cover.
      for (final active in activeCoverPaths) {
        if (active == null || active.isEmpty) continue;
        if (_normalizePath(active) == canonicalFile) return false;
        try {
          final activeFile = File(active);
          if (await activeFile.exists()) {
            final canonicalActive = _normalizePath(
              await activeFile.resolveSymbolicLinks(),
            );
            if (canonicalActive == canonicalFile) return false;
          }
        } catch (error, stack) {
          unawaited(
            ErrorLogger.instance.recordError(
              error,
              stack,
              context: 'PlaylistCoverReferenceCheck',
            ),
          );
          return false;
        }
      }

      await file.delete();
      return true;
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'PlaylistCoverDelete',
        ),
      );
      return false;
    }
  }

  /// Returns `true` if [path] is strictly contained inside the canonical
  /// app-owned covers directory.
  static Future<bool> isManagedCoverPath(String? path) async {
    if (path == null || path.isEmpty) return false;
    try {
      final dir = await _coversDirectory();
      if (dir == null) return false;
      if (await FileSystemEntity.isLink(path)) return false;
      final file = File(path);
      if (!await file.exists()) return false;
      final canonicalDir = _normalizePath(await dir.resolveSymbolicLinks());
      final canonicalFile = _normalizePath(await file.resolveSymbolicLinks());
      final canonicalParent = _normalizePath(
        await file.parent.resolveSymbolicLinks(),
      );
      final dirPrefix = canonicalDir.endsWith('/')
          ? canonicalDir
          : '$canonicalDir/';
      return canonicalFile.startsWith(dirPrefix) &&
          canonicalParent == canonicalDir;
    } catch (_) {
      return false;
    }
  }

  static Future<Directory?> _coversDirectory() async {
    String? basePath = testBaseDirectoryOverride?.path;
    if (basePath == null || basePath.isEmpty) {
      if (Hive.isBoxOpen(HiveBox.playlistsBox)) {
        final boxPath = Hive.box<dynamic>(HiveBox.playlistsBox).path;
        if (boxPath != null && boxPath.isNotEmpty) {
          basePath = File(boxPath).parent.path;
        }
      }
    }
    if (basePath == null || basePath.isEmpty) {
      if (Hive.isBoxOpen(HiveBox.boxName)) {
        final boxPath = Hive.box<dynamic>(HiveBox.boxName).path;
        if (boxPath != null && boxPath.isNotEmpty) {
          basePath = File(boxPath).parent.path;
        }
      }
    }
    if (basePath == null || basePath.isEmpty) {
      return null;
    }

    final dir = Directory('$basePath${Platform.pathSeparator}playlist_covers');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  static String _uniqueFileName(String ext) {
    final ts = DateTime.now().microsecondsSinceEpoch;
    final seq = ++_nonceCounter;
    final randHex = _random
        .nextInt(0x7FFFFFFF)
        .toRadixString(16)
        .padLeft(8, '0');
    return 'cover_${ts}_${seq}_$randHex.$ext';
  }

  static String _normalizePath(String raw) {
    var normalized = raw.replaceAll('\\', '/');
    while (normalized.length > 1 && normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    if (Platform.isWindows) {
      normalized = normalized.toLowerCase();
    }
    return normalized;
  }

  static Future<bool> _verifyBoundedDecode(Uint8List bytes) async {
    ui.Codec? codec;
    ui.FrameInfo? frame;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 64,
        targetHeight: 64,
      );
      frame = await codec.getNextFrame();
      return frame.image.width > 0 && frame.image.height > 0;
    } catch (_) {
      return false;
    } finally {
      frame?.image.dispose();
      codec?.dispose();
    }
  }

  /// Pure-Dart header and container completeness inspection for PNG, JPEG, and
  /// WebP that returns extension and pixel dimensions without decoding the
  /// full bitmap into RAM.
  @visibleForTesting
  static ({String ext, int width, int height})? inspectImageBytes(
    Uint8List bytes,
  ) {
    if (bytes.length < 12) return null;

    // PNG: 8-byte signature + valid chunk chain containing IHDR, non-empty
    // IDAT, and IEND terminator without truncation.
    if (bytes.length >= 33 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47 &&
        bytes[4] == 0x0D &&
        bytes[5] == 0x0A &&
        bytes[6] == 0x1A &&
        bytes[7] == 0x0A &&
        bytes[12] == 0x49 &&
        bytes[13] == 0x48 &&
        bytes[14] == 0x44 &&
        bytes[15] == 0x52) {
      final bd = ByteData.sublistView(bytes, 16, 24);
      final w = bd.getUint32(0, Endian.big);
      final h = bd.getUint32(4, Endian.big);
      var offset = 8;
      var hasIdat = false;
      var hasIend = false;
      while (offset + 12 <= bytes.length) {
        final chunkLen = ByteData.sublistView(
          bytes,
          offset,
          offset + 4,
        ).getUint32(0, Endian.big);
        final chunkEnd = offset + 12 + chunkLen;
        if (chunkEnd > bytes.length || chunkEnd < offset + 12) return null;
        final type = String.fromCharCodes(
          bytes.sublist(offset + 4, offset + 8),
        );
        if (type == 'IDAT' && chunkLen > 0) hasIdat = true;
        if (type == 'IEND') {
          hasIend = true;
          break;
        }
        offset = chunkEnd;
      }
      if (!hasIdat || !hasIend) return null;
      return (ext: 'png', width: w, height: h);
    }

    // JPEG: SOI (FF D8) + SOF0..SOF15 + SOS (FF DA) + trailing EOI (FF D9).
    if (bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF) {
      var offset = 2;
      int? width;
      int? height;
      var hasSos = false;
      while (offset + 2 <= bytes.length) {
        if (bytes[offset] != 0xFF) break;
        while (offset < bytes.length && bytes[offset] == 0xFF) {
          offset++;
        }
        if (offset >= bytes.length) break;
        final marker = bytes[offset++];
        if (marker == 0xD9) break; // EOI
        if (marker == 0xDA) {
          hasSos = true;
          break;
        }
        if (marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
          continue;
        }
        if (offset + 2 > bytes.length) return null;
        final segLen = (bytes[offset] << 8) | bytes[offset + 1];
        if (segLen < 2 || offset + segLen > bytes.length) return null;
        final isSof =
            (marker >= 0xC0 && marker <= 0xC3) ||
            (marker >= 0xC5 && marker <= 0xC7) ||
            (marker >= 0xC9 && marker <= 0xCB) ||
            (marker >= 0xCD && marker <= 0xCF);
        if (isSof && segLen >= 7 && offset + 7 <= bytes.length) {
          height = (bytes[offset + 3] << 8) | bytes[offset + 4];
          width = (bytes[offset + 5] << 8) | bytes[offset + 6];
        }
        offset += segLen;
      }
      var hasEoi = false;
      for (var i = bytes.length - 2; i >= 0; i--) {
        if (bytes[i] == 0xFF && bytes[i + 1] == 0xD9) {
          hasEoi = true;
          break;
        }
      }
      if (width == null || height == null || !hasSos || !hasEoi) return null;
      return (ext: 'jpg', width: width, height: height);
    }

    // WebP: RIFF....WEBP with complete RIFF container length + VP8/VP8L/VP8X.
    if (bytes.length >= 20 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      final riffSize = ByteData.sublistView(
        bytes,
        4,
        8,
      ).getUint32(0, Endian.little);
      if (riffSize < 12 || 8 + riffSize > bytes.length) return null;
      final chunk = String.fromCharCodes(bytes.sublist(12, 16));
      if (chunk == 'VP8 ' &&
          bytes.length >= 30 &&
          bytes[23] == 0x9D &&
          bytes[24] == 0x01 &&
          bytes[25] == 0x2A) {
        final w = ((bytes[26] | (bytes[27] << 8)) & 0x3FFF);
        final h = ((bytes[28] | (bytes[29] << 8)) & 0x3FFF);
        return (ext: 'webp', width: w, height: h);
      }
      if (chunk == 'VP8L' && bytes.length >= 25 && bytes[20] == 0x2F) {
        final bits =
            bytes[21] |
            (bytes[22] << 8) |
            (bytes[23] << 16) |
            (bytes[24] << 24);
        final w = (bits & 0x3FFF) + 1;
        final h = ((bits >> 14) & 0x3FFF) + 1;
        return (ext: 'webp', width: w, height: h);
      }
      if (chunk == 'VP8X' && bytes.length >= 30) {
        final w = 1 + (bytes[24] | (bytes[25] << 8) | (bytes[26] << 16));
        final h = 1 + (bytes[27] | (bytes[28] << 8) | (bytes[29] << 16));
        return (ext: 'webp', width: w, height: h);
      }
    }

    return null;
  }
}
