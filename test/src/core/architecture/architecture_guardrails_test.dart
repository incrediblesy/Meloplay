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

    test('UI-free modules do not transitively import UI libraries', () {
      final violations = <String>[];
      final cache = <String, bool>{};

      bool importsUi(File file, Set<String> visiting) {
        final normalized = file.absolute.path.replaceAll('\\', '/');
        final memo = cache[normalized];
        if (memo != null) return memo;
        if (!visiting.add(normalized)) return false;
        final content = file.readAsStringSync();
        if (_hasUiDependency(content)) {
          cache[normalized] = true;
          return true;
        }
        var result = false;
        final imports = RegExp(r"""(?:import|export|part)\s+'([^']+)'""")
            .allMatches(content);
        for (final match in imports) {
          final uri = match.group(1)!;
          File? target;
          if (uri.startsWith('package:meloplay/')) {
            target = File('lib/${uri.substring('package:meloplay/'.length)}');
          } else if (!uri.startsWith('dart:') && !uri.startsWith('package:')) {
            target = File('${file.parent.path}/$uri');
          }
          if (target != null &&
              target.existsSync() &&
              importsUi(target, visiting)) {
            result = true;
            break;
          }
        }
        visiting.remove(normalized);
        cache[normalized] = result;
        return result;
      }

      for (final file in dartFilesUnder(Directory('lib/src'))) {
        final normalized = file.path.replaceAll('\\', '/');
        if (!_isUiFreeSource(normalized)) continue;
        if (importsUi(file, <String>{})) {
          violations.add(normalized);
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'UI-free modules must not transitively depend on UI packages/BuildContext: $violations',
      );
    });

    test('presentation widgets never resolve the service locator directly', () {
      final violations = <String>[];
      for (final file in dartFilesUnder(libDir)) {
        final normalized = file.path.replaceAll('\\', '/');
        final isPresentation =
            normalized.contains('/presentation/') ||
            normalized.contains('/shared/presentation/') ||
            normalized.contains('/shared/media/presentation/') ||
            normalized.contains('/app/widgets/');
        if (!isPresentation) continue;
        final content = file.readAsStringSync();
        if (content.contains('service_locator.dart') ||
            RegExp(r'\bsl\s*(?:<|\.)').hasMatch(content)) {
          violations.add(normalized);
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Presentation must resolve services through AppScope/composition, never service_locator/sl: $violations',
      );
    });

    test('shared presentation never imports feature code', () {
      final violations = <String>[];
      for (final file in dartFilesUnder(libDir)) {
        final normalized = file.path.replaceAll('\\', '/');
        if (!normalized.contains('/shared/presentation/') &&
            !normalized.contains('/shared/media/presentation/')) {
          continue;
        }
        for (final match in RegExp(
          r"""(?:import|export)\s+'([^']+)'""",
        ).allMatches(file.readAsStringSync())) {
          final uri = match.group(1)!;
          if (uri.startsWith('package:meloplay/src/features/')) {
            violations.add('$normalized -> $uri');
          } else if (!uri.startsWith('dart:') &&
              !uri.startsWith('package:') &&
              !uri.startsWith('file:')) {
            final target = File(
              '${file.parent.path}${Platform.pathSeparator}$uri',
            ).absolute.path.replaceAll('\\', '/');
            if (target.contains('/lib/src/features/')) {
              violations.add('$normalized -> $uri');
            }
          }
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Shared presentation must stay feature-agnostic; move feature-bound app-wide widgets to app/widgets: $violations',
      );
    });

    test('feature presentation never imports another feature presentation', () {
      final violations = <String>[];
      for (final file in dartFilesUnder(libDir)) {
        final normalized = file.path.replaceAll('\\', '/');
        final owner = RegExp(r'/features/([^/]+)/presentation/')
            .firstMatch(normalized)
            ?.group(1);
        if (owner == null) continue;
        for (final match in RegExp(
          r"""(?:import|export)\s+'([^']+)'""",
        ).allMatches(file.readAsStringSync())) {
          final uri = match.group(1)!;
          String? targetPath;
          if (uri.startsWith('package:meloplay/')) {
            targetPath = 'lib/${uri.substring('package:meloplay/'.length)}';
          } else if (!uri.startsWith('dart:') &&
              !uri.startsWith('package:') &&
              !uri.startsWith('file:')) {
            targetPath = File(
              '${file.parent.path}${Platform.pathSeparator}$uri',
            ).absolute.path.replaceAll('\\', '/');
          }
          if (targetPath == null) continue;
          final targetOwner = RegExp(r'/features/([^/]+)/presentation/')
              .firstMatch(targetPath)
              ?.group(1);
          if (targetOwner != null && targetOwner != owner) {
            violations.add('$normalized -> $uri');
          }
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Feature presentation cannot import another feature presentation: $violations',
      );
    });

    test('presentation never imports storage implementations or repositories', () {
      final violations = <String>[];
      final patterns = [
        'package:meloplay/src/core/storage/',
        '/data/repositories/',
        '/data/storage/',
      ];
      for (final file in dartFilesUnder(libDir)) {
        final normalized = file.path.replaceAll('\\', '/');
        final isPresentation =
            normalized.contains('/presentation/') ||
            normalized.contains('/app/widgets/');
        if (!isPresentation) continue;
        for (final match in RegExp(
          r"""(?:import|export)\s+'([^']+)'""",
        ).allMatches(file.readAsStringSync())) {
          final uri = match.group(1)!;
          var target = uri;
          if (!uri.startsWith('package:') &&
              !uri.startsWith('dart:') &&
              !uri.startsWith('file:')) {
            target = File('${file.parent.path}${Platform.pathSeparator}$uri')
                .absolute
                .path
                .replaceAll('\\', '/');
          }
          if (patterns.any((pattern) => target.contains(pattern))) {
            violations.add('$normalized -> $uri');
          }
        }
      }
      expect(
        violations,
        isEmpty,
        reason:
            'Presentation must use cubits/blocs/contracts/preferences, never storage implementations or repositories: $violations',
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
    path.contains('/core/updates/') ||
    path.contains('/core/diagnostics/') ||
    path.contains('/core/platform/') ||
    path.endsWith('/shared/media/artwork/artwork_memory_cache.dart') ||
    path.contains('/shared/media/library/') ||
    path.contains('/shared/media/models/') ||
    path.contains('/data/') ||
    path.contains('/engine/');

bool _hasUiDependency(String source) =>
    source.contains('package:material_ui/material_ui.dart') ||
    source.contains('package:flutter/widgets.dart') ||
    RegExp(r'\bBuildContext\b').hasMatch(source) ||
    RegExp(r'\bScaffoldMessenger\b').hasMatch(source);
