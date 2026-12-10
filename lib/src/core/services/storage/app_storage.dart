import 'dart:io';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';

/// Abstraction over local key-value storage backed by Hive.
abstract class AppStorage {
  T getValue<T>(String key, {required T defaultValue});
  T? getNullable<T>(String key);
  Iterable<String> keysWithPrefix(String prefix);
  Future<void> setValue(String key, dynamic value);
  Future<void> deleteValue(String key);
}

extension StorageDurability on AppStorage {
  Future<void> flush() async {
    final storage = this;
    if (storage is HiveAppStorage) await storage._box.flush();
  }
}

class HiveAppStorage implements AppStorage {
  final Box<dynamic> _box;
  StorageMutationCoordinator? _coordinator;

  HiveAppStorage(this._box);

  Directory? get directory {
    final path = _box.path;
    return path == null ? null : File(path).parent;
  }

  void attachCoordinator(StorageMutationCoordinator coordinator) {
    _coordinator = coordinator;
  }

  Future<void> _write(Future<void> Function() action) {
    final coordinator = _coordinator;
    return coordinator == null || coordinator.isInCurrentZone
        ? action()
        : coordinator.runExclusive(action);
  }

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
  Iterable<String> keysWithPrefix(String prefix) =>
      _box.keys.whereType<String>().where((key) => key.startsWith(prefix));

  @override
  Future<void> setValue(String key, dynamic value) =>
      _write(() => _box.put(key, value));

  @override
  Future<void> deleteValue(String key) => _write(() => _box.delete(key));
}
