import 'package:meloplay/src/core/l10n/translations/en.dart';
import 'package:meloplay/src/core/l10n/translations/es.dart';
import 'package:meloplay/src/core/l10n/translations/ru.dart';
import 'package:meloplay/src/core/l10n/translations/uz.dart';

const Map<String, Map<String, String>> localizedTranslations = {
  'en': enTranslations,
  'ru': ruTranslations,
  'uz': uzTranslations,
  'es': esTranslations,
};

/// Pure-Dart translation lookup usable from UI-free layers such as playback.
String translateKey(
  String languageCode,
  String key, [
  Map<String, Object?>? params,
]) {
  final lang =
      localizedTranslations[languageCode] ?? localizedTranslations['en']!;
  var value = lang[key] ?? localizedTranslations['en']![key] ?? key;
  if (params != null) {
    params.forEach((paramKey, paramValue) {
      value = value.replaceAll('{$paramKey}', paramValue.toString());
    });
  }
  return value;
}
