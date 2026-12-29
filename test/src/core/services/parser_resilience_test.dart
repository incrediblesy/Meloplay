import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/features/metadata/data/mp4_metadata_parser.dart';
import 'package:meloplay/src/features/metadata/data/vorbis_comment_parser.dart';

void main() {
  test('random byte payloads never crash metadata parsers', () {
    final random = Random(20261225);
    for (var i = 0; i < 300; i++) {
      final length = random.nextInt(320);
      final bytes = Uint8List.fromList([
        for (var j = 0; j < length; j++) random.nextInt(256),
      ]);
      expect(() => AudioMetadataReader.parseBytes(bytes), returnsNormally);
      expect(() => VorbisCommentParser.parseComments(bytes), returnsNormally);
      final mp4Bytes = Uint8List.fromList([...ascii.encode('ftyp'), ...bytes]);
      expect(() => Mp4MetadataParser.parse(mp4Bytes), returnsNormally);
    }
  });

  test('crafted ID3 headers with huge/truncated frames remain bounded', () {
    final cases = <Uint8List>[
      Uint8List.fromList([0x49, 0x44, 0x33, 3, 0, 0, 0x7f, 0x7f, 0x7f, 0x7f]),
      Uint8List.fromList([
        0x49,
        0x44,
        0x33,
        4,
        0,
        0x40,
        0x00,
        0x00,
        0x00,
        0x10,
        0x7f,
        0x7f,
        0x7f,
        0x7f,
        0x7f,
        0x7f,
        0x7f,
        0x7f,
        0x7f,
        0x7f,
      ]),
      Uint8List.fromList([
        0x49,
        0x44,
        0x33,
        4,
        0,
        0,
        0x00,
        0x00,
        0x00,
        0x20,
        0x55,
        0x53,
        0x4c,
        0x54,
        0x00,
        0x00,
        0x10,
        0x00,
        0,
        0,
      ]),
    ];
    for (final bytes in cases) {
      final metadata = AudioMetadataReader.parseBytes(bytes);
      expect(metadata.lyrics?.syncedLines.length ?? 0, lessThanOrEqualTo(256));
      expect(
        metadata.lyrics?.plainText?.length ?? 0,
        lessThanOrEqualTo(128 * 1024),
      );
    }
  });

  test('LRC parser bounds malformed and hostile strings', () {
    final random = Random(7);
    const alphabet = '[]0123456789:.-+ \n';
    for (var i = 0; i < 200; i++) {
      final length = random.nextInt(1200);
      final text = String.fromCharCodes([
        for (var j = 0; j < length; j++)
          alphabet.codeUnitAt(random.nextInt(alphabet.length)),
      ]);
      final lines = LrcParser.parse(text);
      expect(lines.length, lessThanOrEqualTo(LrcParser.maxTimestampEntries));
      for (final line in lines) {
        expect(line.timestamp.isNegative, isFalse);
        expect(line.text.length, lessThanOrEqualTo(LrcParser.maxLineLength));
      }
    }
  });

  test('backup decoder rejects malformed JSON with typed errors', () async {
    final fixture = await File('test/fixtures/backup_v3_2_4_6.json')
        .readAsString();
    final valid = jsonDecode(fixture) as Map<String, dynamic>;
    final malformed = <Object?>[
      null,
      [],
      'not-a-map',
      {...valid, 'version': 2},
      {...valid, 'version': '3'},
      {...valid, 'favoriteIds': 'nope'},
      {
        ...valid,
        'favoriteIds': ['missing'],
      },
      {
        ...valid,
        'playCounts': {'1': -1},
      },
      {
        ...valid,
        'tracks': {'bad-ref': null},
      },
      {
        ...valid,
        'settings': {'unknownKey': true},
      },
      {...valid, 'playlists': 'bad'},
      {
        ...valid,
        'lyrics': {
          '1': {'text': null, 'offsetMs': null},
        },
      },
      {
        ...valid,
        'listeningHistory': {'lifetimeSeconds': -1},
      },
    ];
    for (final payload in malformed) {
      expect(
        () => BackupService.decodeBackup(jsonEncode(payload)),
        throwsA(anyOf(isA<FormatException>(), isA<UnsupportedBackupVersion>())),
      );
    }
    expect(
      () => BackupService.decodeBackup('{${'a' * (33 * 1024 * 1024)}'),
      throwsA(isA<BackupTooLarge>()),
    );
  });
}
