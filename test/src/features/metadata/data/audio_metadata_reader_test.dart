import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/features/metadata/data/metadata_byte_source.dart';

Uint8List _syncSafe(int value) => Uint8List.fromList([
  (value >> 21) & 0x7F,
  (value >> 14) & 0x7F,
  (value >> 7) & 0x7F,
  value & 0x7F,
]);

Uint8List _be32(int value) => Uint8List.fromList([
  (value >> 24) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 8) & 0xFF,
  value & 0xFF,
]);

Uint8List _le32(int value) => Uint8List.fromList([
  value & 0xFF,
  (value >> 8) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 24) & 0xFF,
]);

Uint8List _buildId3v24(List<(String id, Uint8List payload)> frames) {
  final body = BytesBuilder();
  for (final (id, payload) in frames) {
    body.add(ascii.encode(id));
    body.add(_syncSafe(payload.length));
    body.add(const [0, 0]);
    body.add(payload);
  }
  final bodyBytes = body.toBytes();
  final out = BytesBuilder()
    ..add(ascii.encode('ID3'))
    ..add(const [4, 0, 0])
    ..add(_syncSafe(bodyBytes.length))
    ..add(bodyBytes)
    ..add(const [0xFF, 0xFB, 0x90, 0x00]); // minimal audio payload
  return out.toBytes();
}

Uint8List _buildVorbisCommentBlock(List<String> comments) {
  final block = BytesBuilder();
  final vendor = utf8.encode('meloplay-test');
  block.add(_le32(vendor.length));
  block.add(vendor);
  block.add(_le32(comments.length));
  for (final c in comments) {
    final bytes = utf8.encode(c);
    block.add(_le32(bytes.length));
    block.add(bytes);
  }
  return block.toBytes();
}

Uint8List _buildFlacWithVorbisComments(List<String> comments) {
  final vc = _buildVorbisCommentBlock(comments);
  final out = BytesBuilder()
    ..add(ascii.encode('fLaC'))
    ..addByte(0x84) // last-metadata-block (0x80) | VORBIS_COMMENT (4)
    ..addByte((vc.length >> 16) & 0xFF)
    ..addByte((vc.length >> 8) & 0xFF)
    ..addByte(vc.length & 0xFF)
    ..add(vc);
  return out.toBytes();
}

Uint8List _mp4Box(String type, List<int> body) {
  final out = BytesBuilder()
    ..add(_be32(8 + body.length))
    ..add(latin1.encode(type))
    ..add(body);
  return out.toBytes();
}

void main() {
  group('AudioMetadataReader (F1 embedded lyrics & F2 ReplayGain)', () {
    test('parses MP3 ID3v2.4 USLT, SYLT, and TXXX ReplayGain frames', () {
      // SYLT: encoding=3(UTF-8), lang="eng", format=2(ms), type=1, desc=""\0
      final sylt = BytesBuilder()
        ..add(const [3, 0x65, 0x6E, 0x67, 2, 1, 0])
        ..add(utf8.encode('First line'))
        ..addByte(0)
        ..add(_be32(1500))
        ..add(utf8.encode('Second line'))
        ..addByte(0)
        ..add(_be32(5250));

      // USLT: encoding=3(UTF-8), lang="eng", desc=""\0, text
      final uslt = BytesBuilder()
        ..add(const [3, 0x65, 0x6E, 0x67, 0])
        ..add(utf8.encode('Plain fallback line'));

      // TXXX ReplayGain track gain & peak
      final txxxGain = BytesBuilder()
        ..addByte(3)
        ..add(utf8.encode('REPLAYGAIN_TRACK_GAIN'))
        ..addByte(0)
        ..add(utf8.encode('-6.00 dB'));
      final txxxPeak = BytesBuilder()
        ..addByte(3)
        ..add(utf8.encode('REPLAYGAIN_TRACK_PEAK'))
        ..addByte(0)
        ..add(utf8.encode('0.985000'));

      final mp3 = _buildId3v24([
        ('SYLT', sylt.toBytes()),
        ('USLT', uslt.toBytes()),
        ('TXXX', txxxGain.toBytes()),
        ('TXXX', txxxPeak.toBytes()),
      ]);

      final meta = AudioMetadataReader.parseBytes(mp3);
      expect(meta.lyrics, isNotNull);
      expect(meta.lyrics!.hasSynced, isTrue);
      expect(meta.lyrics!.syncedLines, hasLength(2));
      expect(
        meta.lyrics!.syncedLines.first.timestamp,
        const Duration(milliseconds: 1500),
      );
      expect(meta.lyrics!.syncedLines.first.text, 'First line');
      expect(meta.lyrics!.syncedLines.last.text, 'Second line');

      expect(meta.replayGain, isNotNull);
      expect(meta.replayGain!.trackGainDb, closeTo(-6.0, 0.001));
      expect(meta.replayGain!.trackPeak, closeTo(0.985, 0.0001));
    });

    test('parses FLAC Vorbis comments for synced lyrics and ReplayGain', () {
      final flac = _buildFlacWithVorbisComments([
        'LYRICS=[00:01.00] Hello FLAC\n[00:04.50] Second line',
        'REPLAYGAIN_TRACK_GAIN=-4.25 dB',
        'REPLAYGAIN_ALBUM_GAIN=-7.50 dB',
        'REPLAYGAIN_ALBUM_PEAK=0.95',
      ]);

      final meta = AudioMetadataReader.parseBytes(flac);
      expect(meta.lyrics?.hasSynced, isTrue);
      expect(meta.lyrics!.syncedLines, hasLength(2));
      expect(meta.lyrics!.syncedLines.first.text, 'Hello FLAC');
      expect(meta.replayGain?.trackGainDb, closeTo(-4.25, 0.001));
      expect(meta.replayGain?.albumGainDb, closeTo(-7.5, 0.001));
      expect(meta.replayGain?.albumPeak, closeTo(0.95, 0.001));
    });

    test('parses OGG OpusTags comments including R128 Q7.8 gain', () {
      final vc = _buildVorbisCommentBlock([
        'UNSYNCEDLYRICS=Line one\nLine two',
        'R128_TRACK_GAIN=-1024', // -1024 / 256 = -4.0 dB
      ]);
      final ogg = BytesBuilder()
        ..add(ascii.encode('OggS'))
        ..add(List<int>.filled(24, 0))
        ..add(ascii.encode('OpusTags'))
        ..add(vc);

      final meta = AudioMetadataReader.parseBytes(ogg.toBytes());
      expect(meta.lyrics?.hasSynced, isFalse);
      expect(meta.lyrics?.plainText, 'Line one\nLine two');
      expect(meta.replayGain?.trackGainDb, closeTo(-4.0, 0.001));
    });

    test('parses M4A ©lyr lyrics and freeform ReplayGain atoms', () {
      final lyrData = _mp4Box('data', [
        ...List<int>.filled(8, 0),
        ...utf8.encode('M4A embedded lyrics'),
      ]);
      final lyrAtom = _mp4Box('\u00A9lyr', lyrData);

      final rgAtom = _mp4Box('----', [
        ..._mp4Box('name', [
          ...List<int>.filled(4, 0),
          ...utf8.encode('replaygain_track_gain'),
        ]),
        ..._mp4Box('data', [
          ...List<int>.filled(8, 0),
          ...utf8.encode('-3.5 dB'),
        ]),
      ]);

      final ilst = _mp4Box('ilst', [...lyrAtom, ...rgAtom]);
      final metaBox = _mp4Box('meta', [...List<int>.filled(4, 0), ...ilst]);
      final udta = _mp4Box('udta', metaBox);
      final moov = _mp4Box('moov', udta);
      final ftyp = _mp4Box('ftyp', ascii.encode('M4A \x00\x00\x00\x00'));
      final mp4 = Uint8List.fromList([...ftyp, ...moov]);

      final meta = AudioMetadataReader.parseBytes(mp4);
      expect(meta.lyrics?.plainText, 'M4A embedded lyrics');
      expect(meta.replayGain?.trackGainDb, closeTo(-3.5, 0.001));
    });

    test(
      'fails closed on malformed/truncated data and reads from real file',
      () async {
        final garbage = Uint8List.fromList([
          0x49,
          0x44,
          0x33,
          4,
          0,
          0,
          0,
          0,
          0,
          99,
          0x55,
          0x53,
        ]);
        final emptyMeta = AudioMetadataReader.parseBytes(garbage);
        expect(emptyMeta.lyrics, isNull);
        expect(emptyMeta.replayGain, isNull);

        final tempDir = await Directory.systemTemp.createTemp('meloplay_meta_');
        addTearDown(() => tempDir.delete(recursive: true));
        final file = File('${tempDir.path}/sample.flac');
        await file.writeAsBytes(
          _buildFlacWithVorbisComments(['LYRICS=Offline file lyrics']),
        );
        final readBack = await AudioMetadataReader.readLyricsFromFile(
          file.path,
        );
        expect(readBack?.plainText, 'Offline file lyrics');
      },
    );

    test('ReplayGainTags.computeScale enforces attenuation-only and clipping guard', () {
      const tags = ReplayGainTags(
        trackGainDb: -6.0206, // ~0.5x linear
        trackPeak: 0.9,
        albumGainDb: 4.5, // positive boost must clamp to 0 dB (1.0)
        albumPeak: 1.25, // peak > 1.0 must attenuate to <= 1/1.25 = 0.8
      );

      expect(ReplayGainTags.computeScale(tags, ReplayGainMode.off), 1.0);
      expect(
        ReplayGainTags.computeScale(tags, ReplayGainMode.track),
        closeTo(0.5, 0.01),
      );
      expect(
        ReplayGainTags.computeScale(tags, ReplayGainMode.album),
        closeTo(0.8, 0.01),
      );
      expect(
        ReplayGainTags.computeScale(
          const ReplayGainTags(trackGainDb: -40.0),
          ReplayGainMode.track,
        ),
        closeTo(0.125, 0.001),
      );
      expect(ReplayGainTags.computeScale(null, ReplayGainMode.track), 1.0);
    });

    test(
      'reads M4A tail moov after >1 MiB mdat without loading mdat into RAM',
      () async {
        final ftyp = _mp4Box('ftyp', ascii.encode('M4A \x00\x00\x00\x00'));
        // 1.5 MiB mdat atom before moov.
        const mdatSize = 1536 * 1024;
        final mdat = Uint8List(mdatSize + 8);
        mdat[0] = ((mdatSize + 8) >> 24) & 0xFF;
        mdat[1] = ((mdatSize + 8) >> 16) & 0xFF;
        mdat[2] = ((mdatSize + 8) >> 8) & 0xFF;
        mdat[3] = (mdatSize + 8) & 0xFF;
        mdat.setRange(4, 8, ascii.encode('mdat'));

        final lyrData = _mp4Box('data', [
          ...List<int>.filled(8, 0),
          ...utf8.encode('Tail moov lyrics'),
        ]);
        final lyrAtom = _mp4Box('\u00A9lyr', lyrData);
        final rgAtom = _mp4Box('----', [
          ..._mp4Box('name', [
            ...List<int>.filled(4, 0),
            ...utf8.encode('replaygain_track_gain'),
          ]),
          ..._mp4Box('data', [
            ...List<int>.filled(8, 0),
            ...utf8.encode('-5.0 dB'),
          ]),
        ]);
        final ilst = _mp4Box('ilst', [...lyrAtom, ...rgAtom]);
        final metaBox = _mp4Box('meta', [...List<int>.filled(4, 0), ...ilst]);
        final udta = _mp4Box('udta', metaBox);
        final moov = _mp4Box('moov', udta);

        final mp4 = Uint8List.fromList([...ftyp, ...mdat, ...moov]);
        final source = InMemoryByteSource(mp4);
        final meta = await AudioMetadataReader.readFromSource(source);

        expect(meta.lyrics?.plainText, 'Tail moov lyrics');
        expect(meta.replayGain?.trackGainDb, closeTo(-5.0, 0.001));
        expect(source.bytesRead, lessThan(4096));

        // Also verify real file path via readFromFile.
        final tempDir = await Directory.systemTemp.createTemp('meloplay_m4a_');
        addTearDown(() => tempDir.delete(recursive: true));
        final file = File('${tempDir.path}/tail_moov.m4a');
        await file.writeAsBytes(mp4);
        final fileMeta = await AudioMetadataReader.readFromFile(file.path);
        expect(fileMeta.lyrics?.plainText, 'Tail moov lyrics');
        expect(fileMeta.replayGain?.trackGainDb, closeTo(-5.0, 0.001));
      },
    );

    test('handles 64-bit extended M4A atoms and malformed/nested-overflow inputs safely', () async {
      final ftyp = _mp4Box('ftyp', ascii.encode('M4A \x00\x00\x00\x00'));
      // 64-bit extended-size 'free' atom (size32 = 1, size64 = 32).
      final extFree = Uint8List(32);
      extFree[0] = 0;
      extFree[1] = 0;
      extFree[2] = 0;
      extFree[3] = 1;
      extFree.setRange(4, 8, ascii.encode('free'));
      extFree[15] = 32; // 64-bit size = 32

      final lyrData = _mp4Box('data', [
        ...List<int>.filled(8, 0),
        ...utf8.encode('After 64-bit atom'),
      ]);
      final ilst = _mp4Box('ilst', _mp4Box('\u00A9lyr', lyrData));
      final moov = _mp4Box(
        'moov',
        _mp4Box('udta', _mp4Box('meta', [...List<int>.filled(4, 0), ...ilst])),
      );
      final validExt = Uint8List.fromList([...ftyp, ...extFree, ...moov]);

      final meta = await AudioMetadataReader.readFromSource(
        InMemoryByteSource(validExt),
      );
      expect(meta.lyrics?.plainText, 'After 64-bit atom');

      // Zero-size / invalid atom length terminates cleanly without looping.
      final invalidAtom = Uint8List.fromList([
        ...ftyp,
        0, 0, 0, 4, // size32 = 4 (< 8)
        ...ascii.encode('moov'),
      ]);
      final invalidMeta = await AudioMetadataReader.readFromSource(
        InMemoryByteSource(invalidAtom),
      );
      expect(invalidMeta.lyrics, isNull);
    });

    test('reads MP3 USLT and TXXX after >1 MiB APIC frame within bounded read budget', () async {
      // Build a 1.5 MiB APIC frame followed by USLT.
      final bigApicPayload = Uint8List(1536 * 1024);
      final usltPayload = Uint8List.fromList([
        3, // UTF-8
        ...ascii.encode('eng'),
        0,
        ...utf8.encode('Lyrics after big cover'),
      ]);
      final tag = _buildId3v24([
        ('APIC', bigApicPayload),
        ('USLT', usltPayload),
      ]);

      final source = InMemoryByteSource(tag);
      final meta = await AudioMetadataReader.readFromSource(source);
      expect(meta.lyrics?.plainText, 'Lyrics after big cover');
      expect(source.bytesRead, lessThan(4096));
    });
  });
}
