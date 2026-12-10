import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/backup/presentation/restore_backup_sheet.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  testWidgets(
    'rejects legacy JSON with a localized error and disables restore',
    (tester) async {
      final service = BackupService(
        storage: FakeAppStorage(),
        playlistDb: PlaylistDB(),
        coordinator: StorageMutationCoordinator(),
      );
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            AppLocalizations.fallbackCupertinoDelegate,
          ],
          home: Scaffold(
            body: Builder(
              builder: (context) => RestoreBackupSheetContent(
                parentContext: context,
                backupService: service,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '{"version":2}');
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Esta versión de la copia de seguridad no es compatible. Solo se pueden restaurar copias exportadas en el formato actual.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );
}
