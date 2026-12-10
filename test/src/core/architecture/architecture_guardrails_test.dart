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
        if (!_isUiFreeSource(normalized)) continue;

        final content = file.readAsStringSync();
        if (_hasUiDependency(content)) {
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

    test('data and engine modules never depend on app composition', () {
      final violations = <String>[];
      for (final file in dartFilesUnder(libDir)) {
        final normalized = file.path.replaceAll('\\', '/');
        if (!_isUiFreeSource(normalized)) continue;
        final imports = RegExp(r"""(?:import|export|part)\s+'([^']+)'""")
            .allMatches(file.readAsStringSync());
        for (final match in imports) {
          final uri = match.group(1)!;
          if (uri.startsWith('package:meloplay/src/app/')) {
            violations.add('$normalized -> $uri');
          } else if (!uri.startsWith('package:') &&
              !uri.startsWith('dart:') &&
              !uri.startsWith('file:')) {
            final target = File(
              '${file.parent.path}${Platform.pathSeparator}$uri',
            ).absolute.path.replaceAll('\\', '/');
            if (target.contains('/lib/src/app/')) {
              violations.add('$normalized -> $uri');
            }
          }
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Data/engine code cannot depend on app composition: $violations',
      );
    });

    test('boundary classifier catches forbidden relocated source paths', () {
      expect(
        _isUiFreeSource('lib/src/features/metadata/data/parser.dart'),
        isTrue,
      );
      expect(
        _isUiFreeSource('lib/src/features/playback/engine/player.dart'),
        isTrue,
      );
      expect(
        _isUiFreeSource('lib/src/features/backup/data/backup_service.dart'),
        isTrue,
      );
      expect(
        _isUiFreeSource('lib/src/shared/media/library/media_library.dart'),
        isTrue,
      );
      expect(_isUiFreeSource('lib/src/core/storage/app_storage.dart'), isTrue);
      expect(_isUiFreeSource('lib/src/app/di/service_locator.dart'), isFalse);
      expect(
        _hasUiDependency("import 'package:material_ui/material_ui.dart';"),
        isTrue,
      );
    });

    test('shared presentation is not nested under core', () {
      expect(
        Directory('lib/src/core/shared').existsSync(),
        isFalse,
        reason:
            'Cross-feature shared presentation belongs under lib/src/shared.',
      );
    });
  });
}

bool _isUiFreeSource(String path) =>
    path.contains('/core/services/') ||
    path.contains('/core/media/') ||
    path.contains('/core/extensions/') ||
    path.contains('/core/storage/') ||
    path.contains('/shared/media/library/') ||
    path.contains('/shared/media/models/') ||
    path.contains('/data/') ||
    path.contains('/engine/');

bool _hasUiDependency(String source) =>
    source.contains('package:material_ui/material_ui.dart') ||
    source.contains('package:flutter/widgets.dart') ||
    RegExp(r'\bBuildContext\b').hasMatch(source) ||
    RegExp(r'\bScaffoldMessenger\b').hasMatch(source);
