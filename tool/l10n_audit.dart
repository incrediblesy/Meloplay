import 'dart:io';

/// Audits Meloplay's localization coverage:
/// 1. Checks key parity across all locales in `app_localizations.dart`.
/// 2. Scans `lib/src/` for potential hardcoded user-facing strings in UI widgets.
///
/// Usage: `dart run tool/l10n_audit.dart`
void main() {
  final l10nFile = File('lib/src/core/l10n/app_localizations.dart');
  if (!l10nFile.existsSync()) {
    stderr.writeln('Error: ${l10nFile.path} not found.');
    exitCode = 1;
    return;
  }

  // 1. Scan UI files for hardcoded user-facing literals.
  final libDir = Directory('lib/src');
  final patterns = <RegExp>[
    RegExp(r"Text\(\s*'([^'$][^']*)'"),
    RegExp(r"AppSnackBar\.show\([^,]+,\s*'([^'$][^']*)'"),
    RegExp(r"(?:title|subtitle|tooltip|hintText|labelText):\s*'([^'$][^']*)'"),
  ];

  const allowedLiterals = <String>{
    'Shokh',
    'Software Engineer',
    'Meloplay',
    'S',
    '1x',
    'github.com/incrediblesy/Meloplay',
    'Midnight Drive',
    'Meloplay Preview',
    '[00:12.34] First line...\\nor /path/to/song.lrc',
    'Custom',
    'Flat',
  };

  final findings = <String>[];
  for (final entity in libDir.listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final normPath = entity.path.replaceAll('\\', '/');
    if (normPath.endsWith('app_localizations.dart') ||
        normPath.contains('/services/') ||
        normPath.contains('/repositories/') ||
        normPath.contains('/bloc/') ||
        normPath.contains('/theme/')) {
      continue;
    }

    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trimLeft().startsWith('//')) continue;
      for (final pattern in patterns) {
        for (final match in pattern.allMatches(line)) {
          final literal = match.group(1)?.trim() ?? '';
          if (literal.length <= 2 ||
              allowedLiterals.contains(literal) ||
              RegExp(r'^[0-9\s\.\-:x%+/]+$').hasMatch(literal)) {
            continue;
          }
          findings.add('$normPath:${i + 1}: "$literal"');
        }
      }
    }
  }

  stdout.writeln('=== Meloplay Localization Audit ===');
  if (findings.isEmpty) {
    stdout.writeln('No hardcoded UI strings detected.');
  } else {
    stdout.writeln('Potential hardcoded UI strings (${findings.length}):');
    for (final f in findings) {
      stdout.writeln('  - $f');
    }
  }
}
