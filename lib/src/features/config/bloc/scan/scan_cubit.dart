import 'package:bloc/bloc.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/hive_box.dart';

part 'scan_state.dart';

class ScanCubit extends Cubit<ScanState> {
  ScanCubit({required this._storage})
    : super(ScanInitial());

  final AppStorage _storage;

  int get minDurationSec => _storage.getValue<int>(
    HiveBox.minSongDurationKey,
    defaultValue: 0,
  );

  int get minSizeKb => _storage.getValue<int>(
    HiveBox.minSongSizeKey,
    defaultValue: 0,
  );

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
}
