// ignore: depend_on_referenced_packages
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/translations/en.dart';
import 'package:meloplay/src/core/l10n/translations/es.dart';
import 'package:meloplay/src/core/l10n/translations/ru.dart';
import 'package:meloplay/src/core/l10n/translations/uz.dart';

/// Lightweight multi-language localization support for Meloplay.
class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const LocalizationsDelegate<CupertinoLocalizations>
      fallbackCupertinoDelegate = _FallbackCupertinoLocalizationsDelegate();

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('ru'),
    Locale('uz'),
    Locale('es'),
  ];

  static const Map<String, String> languageNames = {
    'en': 'English',
    'ru': 'Русский',
    'uz': 'O‘zbekcha',
    'es': 'Español',
  };

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('en'));
  }

  static Set<String> keysForLocale(String languageCode) {
    return _localizedValues[languageCode]?.keys.toSet() ?? const {};
  }

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': enTranslations,
    'ru': ruTranslations,
    'uz': uzTranslations,
    'es': esTranslations,
  };

  String tr(String key, [Map<String, Object?>? params]) {
    final lang =
        _localizedValues[locale.languageCode] ?? _localizedValues['en']!;
    var value = lang[key] ?? _localizedValues['en']![key] ?? key;
    if (params != null) {
      params.forEach((paramKey, paramValue) {
        value = value.replaceAll('{$paramKey}', paramValue.toString());
      });
    }
    return value;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales
      .any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

class _FallbackCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      DefaultCupertinoLocalizations.load(const Locale('en'));

  @override
  bool shouldReload(_FallbackCupertinoLocalizationsDelegate old) => false;
}
