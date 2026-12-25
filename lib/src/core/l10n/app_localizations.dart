// ignore: depend_on_referenced_packages
import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/translations/translations.dart';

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
    return localizedTranslations[languageCode]?.keys.toSet() ?? const {};
  }

  String tr(String key, [Map<String, Object?>? params]) =>
      translateKey(locale.languageCode, key, params);

  /// Localizes an empty/corrupt stored playlist name.
  String playlistName(String? raw) {
    final value = raw?.trim() ?? '';
    return value.isEmpty ? tr('playlistLabel') : value;
  }

  /// Localizes canonical media sentinel labels produced by data grouping.
  String mediaLabel(String? raw, {String fallback = ''}) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return fallback;
    final lower = value.toLowerCase();
    if (lower == 'unknown album') return tr('unknownAlbum');
    if (lower == 'unknown artist') return tr('unknownArtist');
    if (lower == 'various artists') return tr('variousArtists');
    if (lower == 'unknown genre') return tr('unknown');
    return value;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales.any(
    (l) => l.languageCode == locale.languageCode,
  );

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
