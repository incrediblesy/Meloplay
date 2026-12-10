import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/backup_service.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/core/shared/layout/storage_recovery_gate.dart';
import 'package:meloplay/src/core/services/audio/music_player.dart';
import 'package:meloplay/src/features/config/bloc/locale/locale_cubit.dart';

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

  testWidgets(
    'failed startup isolates app services until a localized retry recovers state',
    (tester) async {
      final storage = _RecoveryFaultStorage();
      final playlistDb = PlaylistDB();
      await storage.setValue(HiveBox.localeKey, 'en');
      await storage.setValue(HiveBox.pendingPlaybackJournalKey, {
        HiveBox.localeKey: 'es',
      });
      storage.failRecovery = true;
      initStorage(storage: storage, playlistDb: playlistDb);
      final coordinator = sl<StorageMutationCoordinator>();
      coordinator.blockMutationsForRecovery();
      tester.binding.platformDispatcher.localesTestValue = const [Locale('es')];
      addTearDown(tester.binding.platformDispatcher.clearLocalesTestValue);

      LocaleCubit? locale;
      await tester.pumpWidget(
        StorageRecoveryGate(
          recover: () async {
            await recoverStartupStorage();
            init(storage: storage, playlistDb: playlistDb);
          },
          app: Builder(
            builder: (_) {
              locale ??= sl<LocaleCubit>();
              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsOneWidget);
      expect(coordinator.isRecoveryBlocked, isTrue);
      expect(sl.isRegistered<MusicPlayer>(), isFalse);
      expect(sl.isRegistered<LocaleCubit>(), isFalse);
      expect(locale, isNull);

      storage.failRecovery = false;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsNothing);
      expect(coordinator.isRecoveryBlocked, isFalse);
      expect(sl.isRegistered<MusicPlayer>(), isTrue);
      expect(locale?.state, const Locale('es'));
      await locale?.close();
    },
  );
}

class _RecoveryFaultStorage extends FakeAppStorage {
  bool failRecovery = false;

  @override
  Future<void> setValue(String key, dynamic value) async {
    if (failRecovery && key == HiveBox.localeKey) {
      throw StateError('Recovery write failed');
    }
    await super.setValue(key, value);
  }
}
