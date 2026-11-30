import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/helpers/lrc_parser.dart';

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
  });
}
