import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';

void main() {
  group('AppLocalizations key parity', () {
    test('all supported locales define identical non-empty keys', () {
      final enKeys = AppLocalizations.keysForLocale('en');
      expect(enKeys, isNotEmpty);

      final placeholderRe = RegExp(r'\{[a-zA-Z0-9_]+\}');
      const enL10n = AppLocalizations(Locale('en'));

      for (final locale in AppLocalizations.supportedLocales) {
        final code = locale.languageCode;
        final keys = AppLocalizations.keysForLocale(code);

        final missing = enKeys.difference(keys);
        final extra = keys.difference(enKeys);
        expect(
          missing,
          isEmpty,
          reason: 'Locale "$code" is missing keys: $missing',
        );
        expect(
          extra,
          isEmpty,
          reason: 'Locale "$code" has extra keys not in en: $extra',
        );

        final l10n = AppLocalizations(locale);
        for (final key in enKeys) {
          final translated = l10n.tr(key);
          expect(
            translated.trim(),
            isNotEmpty,
            reason: 'Locale "$code" has empty translation for "$key"',
          );

          final enPlaceholders = placeholderRe
              .allMatches(enL10n.tr(key))
              .map((m) => m.group(0)!)
              .toSet();
          final localePlaceholders = placeholderRe
              .allMatches(translated)
              .map((m) => m.group(0)!)
              .toSet();
          expect(
            localePlaceholders,
            enPlaceholders,
            reason:
                'Locale "$code" key "$key" has mismatched placeholders: expected $enPlaceholders, got $localePlaceholders',
          );
        }
      }
    });

    test('every tr(\'key\') call in lib/ references a valid key', () {
      final enKeys = AppLocalizations.keysForLocale('en');
      final trCallRe = RegExp(r"""\.tr\(\s*['"]([a-zA-Z0-9_]+)['"]""");
      final missingCalls = <String>[];

      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final content = file.readAsStringSync();
        for (final match in trCallRe.allMatches(content)) {
          final key = match.group(1)!;
          if (!enKeys.contains(key)) {
            missingCalls.add('${file.path}: "$key"');
          }
        }
      }

      expect(
        missingCalls,
        isEmpty,
        reason:
            'Found tr() calls with undefined keys:\n${missingCalls.join('\n')}',
      );
    });

    test('UI files do not contain hardcoded user-facing English strings', () {
      const allowedLiterals = <String>{
        'Shokh',
        'Software Engineer',
        'Meloplay',
        'Meloplay •',
        'EQ',
        'LRC',
        'M3U',
        'M3U8',
        'JSON',
        'Android',
        'Material You',
        'AMOLED',
        'UTF-8',
        'OK',
      };

      // Matches multi-line Text('...'), AppSnackBar.show(ctx, '...'),
      // tooltip: '...', hintText: '...', labelText: '...' with string literals.
      final uiStringRe = RegExp(
        r"""(?:Text\s*\(|AppSnackBar\.show\s*\([^,]+,|tooltip\s*:|hintText\s*:|labelText\s*:)\s*(['"])([^'"$\\]+)\1""",
        multiLine: true,
      );
      final hasLettersRe = RegExp(r'[a-zA-Z]{2,}');
      final violations = <String>[];

      for (final file
          in Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))) {
        final normalized = file.path.replaceAll('\\', '/');
        if (normalized.contains('/core/l10n/')) continue;

        final content = file.readAsStringSync();
        for (final match in uiStringRe.allMatches(content)) {
          final literal = match.group(2)!.trim();
          if (!hasLettersRe.hasMatch(literal)) continue;
          if (allowedLiterals.contains(literal)) continue;
          if (RegExp(r'^[\d.\-+:\s/]+(?:Hz|kHz|dB|ms|KB|MB|GB|x|s|m|h)?$')
              .hasMatch(literal)) {
            continue;
          }
          if (literal.startsWith('/') || literal.contains('://')) continue;
          final lineNumber =
              '\n'.allMatches(content.substring(0, match.start)).length + 1;
          violations.add('$normalized:$lineNumber: "$literal"');
        }
      }

      expect(
        violations,
        isEmpty,
        reason:
            'Found hardcoded UI strings (route through AppLocalizations.of(context).tr(...)):\n${violations.join('\n')}',
      );
    });

    test('tr interpolates parameters across locales', () {
      const ru = AppLocalizations(Locale('ru'));
      expect(
        ru.tr('restoredBackupSummary', {'playlists': 2, 'favorites': 5}),
        'Восстановлено плейлистов: 2, избранного: 5',
      );
      expect(
        ru.tr('importedSongsInto', {'count': 3, 'name': 'Mix'}),
        'Импортировано треков: 3 в «Mix»',
      );
    });
  });

  test('playlistName localizes empty stored names', () {
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = AppLocalizations(locale);
      expect(l10n.playlistName('  '), l10n.tr('playlistLabel'));
      expect(l10n.playlistName('Chill'), 'Chill');
    }
  });
}
