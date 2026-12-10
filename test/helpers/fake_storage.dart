import 'package:meloplay/src/core/services/storage/app_storage.dart';

class FakeAppStorage implements AppStorage {
  final Map<String, dynamic> _data = {};

  @override
  T getValue<T>(String key, {required T defaultValue}) {
    final value = _data[key];
    if (value is T) return value;
    return defaultValue;
  }

  @override
  T? getNullable<T>(String key) {
    final value = _data[key];
    if (value is T) return value;
    return null;
  }

  @override
  Iterable<String> keysWithPrefix(String prefix) =>
      _data.keys.where((key) => key.startsWith(prefix));

  @override
  Future<void> setValue(String key, dynamic value) async {
    _data[key] = value;
  }

  @override
  Future<void> deleteValue(String key) async {
    _data.remove(key);
  }
}
