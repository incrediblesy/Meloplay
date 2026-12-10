import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/metadata/data/metadata_byte_source.dart';

void main() {
  group('Seekable metadata byte sources', () {
    test('file source performs bounded random-access reads', () async {
      final file = File(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'meloplay_metadata_${DateTime.now().microsecondsSinceEpoch}.bin',
      );
      addTearDown(() async {
        if (await file.exists()) await file.delete();
      });
      await file.writeAsBytes([1, 2, 3, 4, 5]);
      final handle = await file.open(mode: FileMode.read);
      addTearDown(handle.close);
      final source = FileSeekableByteSource(handle, 5);

      expect(await source.readAt(3, 2), Uint8List.fromList([4, 5]));
      expect(await source.readAt(0, 3), Uint8List.fromList([1, 2, 3]));
      expect(source.bytesRead, 5);
    });

    test(
      'in-memory source rejects reads exceeding the shared byte budget',
      () async {
        final source = InMemoryByteSource(
          Uint8List(metadataReadBudgetBytes + 1),
        );

        await expectLater(
          source.readAt(0, metadataReadBudgetBytes + 1),
          throwsFormatException,
        );
        expect(source.bytesRead, 0);
      },
    );
  });
}
