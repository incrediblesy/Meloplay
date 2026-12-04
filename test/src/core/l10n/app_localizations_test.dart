import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';

void main() {
  group('AppLocalizations key parity', () {
    test('all supported locales define identical non-empty keys', () {
      final enKeys = AppLocalizations.keysForLocale('en');
      expect(enKeys, isNotEmpty);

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
          expect(
            l10n.tr(key).trim(),
            isNotEmpty,
            reason: 'Locale "$code" has empty translation for "$key"',
          );
        }
      }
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
}
