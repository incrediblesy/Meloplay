import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Architecture & UI boundary guardrails', () {
    final libDir = Directory('lib');

    List<File> dartFilesUnder(Directory dir) => dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();

    test('lib/ never imports package:flutter/material.dart directly', () {
      final violations = <String>[];
      for (final file in dartFilesUnder(libDir)) {
        final content = file.readAsStringSync();
        if (content.contains('package:flutter/material.dart')) {
          violations.add(file.path);
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Use package:material_ui/material_ui.dart instead of package:flutter/material.dart: $violations',
      );
    });

    test('services and repositories do not import UI packages or BuildContext', () {
      final violations = <String>[];
      for (final file in dartFilesUnder(libDir)) {
        final normalized = file.path.replaceAll('\\', '/');
        final isServiceOrRepo =
            normalized.contains('/core/services/') ||
            normalized.contains('/data/repositories/');
        if (!isServiceOrRepo) continue;

        final content = file.readAsStringSync();
        if (content.contains('package:material_ui/material_ui.dart') ||
            content.contains('package:flutter/widgets.dart') ||
            RegExp(r'\bBuildContext\b').hasMatch(content) ||
            RegExp(r'\bScaffoldMessenger\b').hasMatch(content)) {
          violations.add(normalized);
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Services and repositories must stay UI-free (no material_ui/BuildContext): $violations',
      );
    });
  });
}
