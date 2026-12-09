import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/storage/playlist_cover_storage.dart';

Uint8List _fakePng({required int width, required int height}) {
  final bytes = Uint8List(32);
  // PNG signature
  bytes.setRange(0, 8, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  // IHDR chunk length (13) + type 'IHDR'
  bytes.setRange(8, 16, [0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52]);
  final bd = ByteData.sublistView(bytes, 16, 24);
  bd.setUint32(0, width, Endian.big);
  bd.setUint32(4, height, Endian.big);
  return bytes;
}

void main() {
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

    test('imports valid PNG with unique filenames and never modifies/deletes original', () async {
      final userFile = File('${tempRoot.path}/user_photo.png');
      final png = _fakePng(width: 512, height: 512);
      await userFile.writeAsBytes(png);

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

    test(
      'rejects decompression-bomb image dimensions exceeding 4096x4096',
      () async {
        final bombFile = File('${tempRoot.path}/bomb.png');
        await bombFile.writeAsBytes(_fakePng(width: 5000, height: 5000));

        final imported = await PlaylistCoverStorage.importCoverFile(
          bombFile.path,
        );
        expect(imported, isNull);
      },
    );

    test('returns null instead of falling back to systemTemp when persistent storage is unavailable', () async {
      final userFile = File('${tempRoot.path}/valid.png');
      await userFile.writeAsBytes(_fakePng(width: 256, height: 256));
      PlaylistCoverStorage.testBaseDirectoryOverride = null;

      final imported = await PlaylistCoverStorage.importCoverFile(
        userFile.path,
      );
      expect(imported, isNull);
    });

    test('deleteIfUnreferenced enforces canonical containment and blocks prefix collision and traversal', () async {
      final userFile = File('${tempRoot.path}/original_user.png');
      await userFile.writeAsBytes(_fakePng(width: 200, height: 200));

      // Prefix-collision sibling directory: playlist_covers_evil
      final evilDir = Directory('${tempRoot.path}/playlist_covers_evil');
      await evilDir.create(recursive: true);
      final evilFile = File('${evilDir.path}/victim.png');
      await evilFile.writeAsBytes(_fakePng(width: 200, height: 200));

      final managed = await PlaylistCoverStorage.importCoverFile(userFile.path);
      expect(managed, isNotNull);

      // Traversal path pointing back to original_user.png
      final traversalPath =
          '${tempRoot.path}/playlist_covers/../original_user.png';

      // All outside/traversal/referenced deletions must be refused.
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

      // Unreferenced managed file IS deleted cleanly.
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
