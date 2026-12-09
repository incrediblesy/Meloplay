import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/backup_service.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';

import '../../../helpers/fake_storage.dart';

void main() {
  tearDown(() async {
    await sl.reset();
  });

  test(
    'init registers BackupService and startup dependencies cleanly',
    () async {
      final storage = FakeAppStorage();
      final playlistDb = PlaylistDB();

      init(storage: storage, playlistDb: playlistDb);

      expect(sl.isRegistered<AppStorage>(), isTrue);
      expect(sl.isRegistered<PlaylistDB>(), isTrue);
      expect(sl.isRegistered<BackupService>(), isTrue);

      final backupService = sl<BackupService>();
      expect(await backupService.recoverPendingRestore(), isFalse);
    },
  );
}
