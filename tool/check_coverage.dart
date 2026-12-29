import 'dart:io';

void main(List<String> args) {
  if (args.isEmpty || args.length > 2) {
    stderr.writeln(
      'Usage: dart run tool/check_coverage.dart <lcov.info> [minPercent]',
    );
    exit(2);
  }
  final file = File(args[0]);
  if (!file.existsSync()) {
    stderr.writeln('Coverage file not found: ${args[0]}');
    exit(2);
  }
  final minPercent = args.length == 2 ? (double.tryParse(args[1]) ?? 0) : 0;
  var found = 0;
  var hit = 0;
  for (final line in file.readAsLinesSync()) {
    if (line.startsWith('LF:')) {
      found += int.tryParse(line.substring(3)) ?? 0;
    } else if (line.startsWith('LH:')) {
      hit += int.tryParse(line.substring(3)) ?? 0;
    }
  }
  if (found == 0) {
    stderr.writeln('No coverage lines found in ${args[0]}');
    exit(1);
  }
  final percent = hit / found * 100;
  stdout.writeln(
    'Line coverage: ${percent.toStringAsFixed(2)}% ($hit/$found), minimum: ${minPercent.toStringAsFixed(2)}%',
  );
  if (percent + 1e-9 < minPercent) {
    stderr.writeln('Coverage regression: below minimum threshold.');
    exit(1);
  }
}
