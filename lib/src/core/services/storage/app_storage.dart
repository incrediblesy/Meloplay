import 'package:hive_flutter/hive_flutter.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';

/// Abstraction over local key-value storage backed by Hive.
abstract class AppStorage {
  T getValue<T>(String key, {required T defaultValue});
  T? getNullable<T>(String key);
  Future<void> setValue(String key, dynamic value);
  Future<void> deleteValue(String key);
}

class HiveAppStorage implements AppStorage {
  final Box<dynamic> _box;

  HiveAppStorage(this._box);

  static Future<HiveAppStorage> initAndOpen() async {
    await Hive.initFlutter();
    final box = await Hive.openBox<dynamic>(HiveBox.boxName);
    return HiveAppStorage(box);
  }

  @override
  T getValue<T>(String key, {required T defaultValue}) {
    final value = _box.get(key, defaultValue: defaultValue);
    if (value is T) return value;
    return defaultValue;
  }

  @override
  T? getNullable<T>(String key) {
    final value = _box.get(key);
    if (value is T) return value;
    return null;
  }

  @override
  Future<void> setValue(String key, dynamic value) async {
    await _box.put(key, value);
  }

  @override
  Future<void> deleteValue(String key) async {
    await _box.delete(key);
  }
}
