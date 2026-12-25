import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';

void main() {
  group('LrcParser', () {
    test('parses single and multi-timestamp lines in chronological order', () {
      const sample = '''
[ar:Demo Artist]
[00:12.50]First line
[00:05.00][00:25.00]Chorus line
[00:18.125]Second line
''';

      final lines = LrcParser.parse(sample);

      expect(lines.length, 4);
      expect(lines[0].text, 'Chorus line');
      expect(lines[0].timestamp, const Duration(seconds: 5));
      expect(lines[1].text, 'First line');
      expect(
        lines[1].timestamp,
        const Duration(seconds: 12, milliseconds: 500),
      );
      expect(lines[2].text, 'Second line');
      expect(
        lines[2].timestamp,
        const Duration(seconds: 18, milliseconds: 125),
      );
      expect(lines[3].text, 'Chorus line');
      expect(lines[3].timestamp, const Duration(seconds: 25));
    });

    test('activeLineIndex finds the exact active lyric line', () {
      final lines = LrcParser.parse('''
[00:10.00]Line 1
[00:20.00]Line 2
[00:30.00]Line 3
''');

      expect(LrcParser.activeLineIndex(lines, const Duration(seconds: 5)), -1);
      expect(LrcParser.activeLineIndex(lines, const Duration(seconds: 10)), 0);
      expect(LrcParser.activeLineIndex(lines, const Duration(seconds: 25)), 1);
      expect(LrcParser.activeLineIndex(lines, const Duration(seconds: 45)), 2);
    });

    test(
      'applies [offset:...] tag once and clamps negative timestamps to zero',
      () {
        final lines = LrcParser.parse('''
[offset:+1000]
[00:00.50]Early
[00:05.00]Shifted
''');
        expect(lines, hasLength(2));
        expect(lines[0].timestamp, Duration.zero);
        expect(lines[1].timestamp, const Duration(seconds: 4));
      },
    );

    test('rejects oversized and invalid-UTF8 files in readBoundedImportFile and loadSidecar', () async {
      final tempDir = await Directory.systemTemp.createTemp('meloplay_lrc_');
      addTearDown(() => tempDir.delete(recursive: true));

      final bigFile = File('${tempDir.path}/huge.lrc');
      await bigFile.writeAsBytes(
        List<int>.filled(LrcParser.maxLyricsBytes + 64, 0x41),
      );
      await expectLater(
        LrcParser.readBoundedImportFile(bigFile.path),
        throwsA(isA<LrcImportException>()),
      );

      // Sidecar fallback returns empty list without throwing.
      expect(await LrcParser.loadSidecar('${tempDir.path}/huge.mp3'), isEmpty);

      final badUtf8 = File('${tempDir.path}/bad.lrc');
      await badUtf8.writeAsBytes([0xFF, 0xFE, 0x80, 0x81]);
      await expectLater(
        LrcParser.readBoundedImportFile(badUtf8.path),
        throwsA(isA<LrcImportException>()),
      );
    });

    test(
      'loadSidecar handles dotted folders and extensionless audio names',
      () async {
        final tempDir = await Directory.systemTemp.createTemp('meloplay_lrc_');
        addTearDown(() => tempDir.delete(recursive: true));
        final dottedDir = Directory('${tempDir.path}/Album.1');
        await dottedDir.create(recursive: true);
        await File('${dottedDir.path}/song.lrc')
            .writeAsString('[00:01.00] Dotted folder lyric');

        final lines = await LrcParser.loadSidecar('${dottedDir.path}/song');
        expect(lines, hasLength(1));
        expect(lines.single.text, 'Dotted folder lyric');
      },
    );
  });
}
