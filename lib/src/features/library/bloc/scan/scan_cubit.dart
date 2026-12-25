import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';

part 'scan_state.dart';

class ScanCubit extends Cubit<ScanState> {
  ScanCubit({required this._storage}) : super(ScanInitial());

  final AppStorage _storage;

  int get minDurationSec =>
      _storage.getValue<int>(HiveBox.minSongDurationKey, defaultValue: 0);

  int get minSizeKb =>
      _storage.getValue<int>(HiveBox.minSongSizeKey, defaultValue: 0);

  List<String> get excludedFolders {
    final raw = _storage.getValue<List<dynamic>>(
      HiveBox.excludedFoldersKey,
      defaultValue: const <dynamic>[],
    );
    return raw.map((e) => e.toString()).toList();
  }

  Future<void> _update(String context, Future<void> Function() write) async {
    try {
      if (!isClosed) emit(ScanInitial());
      await write();
      if (!isClosed) emit(ScanSettingsUpdated());
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(error, stack, context: context),
      );
      rethrow;
    }
  }

  Future<void> setDuration(int durationValue) => _update(
    'ScanCubit.setDuration',
    () => _storage.setValue(HiveBox.minSongDurationKey, durationValue),
  );

  Future<void> setSize(int sizeValue) => _update(
    'ScanCubit.setSize',
    () => _storage.setValue(HiveBox.minSongSizeKey, sizeValue),
  );

  Future<void> toggleFolderExcluded(String folderPath) =>
      _update('ScanCubit.toggleFolderExcluded', () async {
        final current = List<String>.from(excludedFolders);
        if (current.contains(folderPath)) {
          current.remove(folderPath);
        } else {
          current.add(folderPath);
        }
        await _storage.setValue(HiveBox.excludedFoldersKey, current);
      });

  Future<void> clearExcludedFolders() => _update(
    'ScanCubit.clearExcludedFolders',
    () => _storage.setValue(HiveBox.excludedFoldersKey, const <String>[]),
  );
}
