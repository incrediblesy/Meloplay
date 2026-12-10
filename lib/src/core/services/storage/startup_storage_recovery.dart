import 'package:flutter/foundation.dart';
import 'package:meloplay/src/core/services/storage/backup_service.dart';

class StartupStorageRecovery extends ChangeNotifier {
  StartupStorageRecovery(this._backupService);

  final BackupService _backupService;
  bool isRequired = false;
  bool isRetrying = false;

  void requireRecovery() {
    isRequired = true;
    notifyListeners();
  }

  Future<void> retry() async {
    if (isRetrying) return;
    isRetrying = true;
    notifyListeners();
    try {
      await _backupService.recoverPendingRestore();
      isRequired = false;
    } finally {
      isRetrying = false;
      notifyListeners();
    }
  }
}
