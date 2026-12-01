import 'package:flutter_test/flutter_test.dart';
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
  });
}
