import 'package:bloc/bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';

/// Persists and broadcasts the user's selected app [Locale] (`null` = system).
class LocaleCubit extends Cubit<Locale?> {
  LocaleCubit({required this.storage}) : super(_loadInitial(storage));

  final AppStorage storage;

  static Locale? _loadInitial(AppStorage storage) {
    final code = storage.getNullable<String>(HiveBox.localeKey);
    if (code == null || code.isEmpty) return null;
    return Locale(code);
  }

  Future<void> setLocale(Locale? locale) async {
    if (locale == null) {
      await storage.deleteValue(HiveBox.localeKey);
    } else {
      await storage.setValue(HiveBox.localeKey, locale.languageCode);
    }
    emit(locale);
  }

  void reload() => emit(_loadInitial(storage));
}
