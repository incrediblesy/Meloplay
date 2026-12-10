import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_cover_storage.dart';

/// Real, valid 1x1 red PNG image (decodable by dart:ui).
final Uint8List _valid1x1Png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Truncated header-only PNG (valid signature + IHDR, missing IDAT & IEND).
Uint8List _truncatedPng({required int width, required int height}) {
  final bytes = Uint8List(32);
  bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  bytes.setRange(8, 16, [0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52]);
  final bd = ByteData.sublistView(bytes, 16, 24);
  bd.setUint32(0, width, Endian.big);
  bd.setUint32(4, height, Endian.big);
  return bytes;
}

/// Corrupted PNG with valid IHDR + non-empty garbage IDAT + IEND.
Uint8List _corruptedPayloadPng() {
  final copy = Uint8List.fromList(_valid1x1Png);
  // Corrupt the compressed IDAT payload bytes inside the valid PNG container.
  for (var i = 41; i < 49; i++) {
    copy[i] ^= 0xFF;
  }
  return copy;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PlaylistCoverStorage security & containment', () {
    late Directory tempRoot;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('meloplay_cover_sec_');
      PlaylistCoverStorage.testBaseDirectoryOverride = tempRoot;
    });

    tearDown(() async {
      PlaylistCoverStorage.testBaseDirectoryOverride = null;
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('imports valid decodable PNG with unique filenames and never modifies/deletes original', () async {
      final userFile = File('${tempRoot.path}/user_photo.png');
      await userFile.writeAsBytes(_valid1x1Png);

      final imported1 = await PlaylistCoverStorage.importCoverFile(
        userFile.path,
      );
      final imported2 = await PlaylistCoverStorage.importCoverFile(
        userFile.path,
      );

      expect(imported1, isNotNull);
      expect(imported2, isNotNull);
      expect(imported1, isNot(equals(imported2)));
      expect(await File(imported1!).exists(), isTrue);
      expect(await File(imported2!).exists(), isTrue);
      expect(await userFile.exists(), isTrue);
      expect(await PlaylistCoverStorage.isManagedCoverPath(imported1), isTrue);
      expect(
        await PlaylistCoverStorage.isManagedCoverPath(userFile.path),
        isFalse,
      );
    });

    test('rejects truncated header-only PNG and corrupted compressed image payloads', () async {
      final truncatedFile = File('${tempRoot.path}/truncated.png');
      await truncatedFile.writeAsBytes(_truncatedPng(width: 256, height: 256));
      expect(
        await PlaylistCoverStorage.importCoverFile(truncatedFile.path),
        isNull,
      );

      final corruptedFile = File('${tempRoot.path}/corrupted.png');
      await corruptedFile.writeAsBytes(_corruptedPayloadPng());
      expect(
        await PlaylistCoverStorage.importCoverFile(corruptedFile.path),
        isNull,
      );

      // Truncated JPEG (SOI + SOF0 without SOS/EOI) is rejected.
      final truncatedJpeg = File('${tempRoot.path}/truncated.jpg');
      await truncatedJpeg.writeAsBytes([
        0xFF,
        0xD8,
        0xFF,
        0xC0,
        0x00,
        0x0B,
        0x08,
        0x00,
        0x10,
        0x00,
        0x10,
        0x01,
        0x01,
        0x11,
        0x00,
      ]);
      expect(
        await PlaylistCoverStorage.importCoverFile(truncatedJpeg.path),
        isNull,
      );
    });

    test(
      'rejects decompression-bomb image dimensions exceeding 4096x4096',
      () async {
        final bombFile = File('${tempRoot.path}/bomb.png');
        await bombFile.writeAsBytes(_truncatedPng(width: 5000, height: 5000));

        final imported = await PlaylistCoverStorage.importCoverFile(
          bombFile.path,
        );
        expect(imported, isNull);
      },
    );

    test('returns null instead of falling back to systemTemp when persistent storage is unavailable', () async {
      final userFile = File('${tempRoot.path}/valid.png');
      await userFile.writeAsBytes(_valid1x1Png);
      PlaylistCoverStorage.testBaseDirectoryOverride = null;

      final imported = await PlaylistCoverStorage.importCoverFile(
        userFile.path,
      );
      expect(imported, isNull);
    });

    test('deleteIfUnreferenced enforces canonical containment and blocks prefix collision and traversal', () async {
      final userFile = File('${tempRoot.path}/original_user.png');
      await userFile.writeAsBytes(_valid1x1Png);

      // Prefix-collision sibling directory: playlist_covers_evil
      final evilDir = Directory('${tempRoot.path}/playlist_covers_evil');
      await evilDir.create(recursive: true);
      final evilFile = File('${evilDir.path}/victim.png');
      await evilFile.writeAsBytes(_valid1x1Png);

      final managed = await PlaylistCoverStorage.importCoverFile(userFile.path);
      expect(managed, isNotNull);

      final traversalPath =
          '${tempRoot.path}/playlist_covers/../original_user.png';

      expect(
        await PlaylistCoverStorage.deleteIfUnreferenced(
          userFile.path,
          activeCoverPaths: const [],
        ),
        isFalse,
      );
      expect(
        await PlaylistCoverStorage.deleteIfUnreferenced(
          evilFile.path,
          activeCoverPaths: const [],
        ),
        isFalse,
      );
      expect(
        await PlaylistCoverStorage.deleteIfUnreferenced(
          traversalPath,
          activeCoverPaths: const [],
        ),
        isFalse,
      );
      expect(
        await PlaylistCoverStorage.deleteIfUnreferenced(
          managed,
          activeCoverPaths: [managed],
        ),
        isFalse,
      );

      expect(await userFile.exists(), isTrue);
      expect(await evilFile.exists(), isTrue);
      expect(await File(managed!).exists(), isTrue);

      expect(
        await PlaylistCoverStorage.deleteIfUnreferenced(
          managed,
          activeCoverPaths: const [],
        ),
        isTrue,
      );
      expect(await File(managed).exists(), isFalse);
      expect(await userFile.exists(), isTrue);
    });
  });
}
