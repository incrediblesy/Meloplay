import 'package:bloc/bloc.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';

part 'scan_state.dart';

class ScanCubit extends Cubit<ScanState> {
  ScanCubit({required this._storage}) : super(ScanInitial());

  final AppStorage _storage;

  int get minDurationSec => _storage.getValue<int>(
    HiveBox.minSongDurationKey,
    defaultValue: 0,
  );

  int get minSizeKb => _storage.getValue<int>(
    HiveBox.minSongSizeKey,
    defaultValue: 0,
  );

  List<String> get excludedFolders {
    final raw = _storage.getValue<List<dynamic>>(
      HiveBox.excludedFoldersKey,
      defaultValue: const <dynamic>[],
    );
    return raw.map((e) => e.toString()).toList();
  }

  Future<void> setDuration(int durationValue) async {
    emit(ScanInitial());
    await _storage.setValue(HiveBox.minSongDurationKey, durationValue);
    emit(ScanSettingsUpdated());
  }

  Future<void> setSize(int sizeValue) async {
    emit(ScanInitial());
    await _storage.setValue(HiveBox.minSongSizeKey, sizeValue);
    emit(ScanSettingsUpdated());
  }

  Future<void> toggleFolderExcluded(String folderPath) async {
    emit(ScanInitial());
    final current = List<String>.from(excludedFolders);
    if (current.contains(folderPath)) {
      current.remove(folderPath);
    } else {
      current.add(folderPath);
    }
    await _storage.setValue(HiveBox.excludedFoldersKey, current);
    emit(ScanSettingsUpdated());
  }

  Future<void> clearExcludedFolders() async {
    emit(ScanInitial());
    await _storage.setValue(HiveBox.excludedFoldersKey, const <String>[]);
    emit(ScanSettingsUpdated());
  }
}
