import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/preferences/app_storage_preferences.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/presentation/config/library_tabs_config.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('Library tab customization (U03)', () {
    test('resolveVisibleLibraryTabs respects persisted order, hidden tabs, unknown IDs, and keeps at least 1 tab', () async {
      final storage = FakeAppStorage();
      expect(
        resolveVisibleLibraryTabs(AppStoragePreferences(storage)),
        defaultLibraryTabOrder,
      );

      await storage.setValue(HiveBox.libraryTabsOrderKey, [
        'albums',
        'unknownFutureTab',
        'songs',
        'folders',
      ]);
      await storage.setValue(HiveBox.libraryHiddenTabsKey, ['genres']);

      expect(resolveVisibleLibraryTabs(AppStoragePreferences(storage)), [
        'albums',
        'songs',
        'folders',
        'artists',
      ]);

      // Hiding all tabs must fall back to default rather than empty tab bar.
      await storage.setValue(
        HiveBox.libraryHiddenTabsKey,
        defaultLibraryTabOrder,
      );
      expect(
        resolveVisibleLibraryTabs(AppStoragePreferences(storage)),
        defaultLibraryTabOrder,
      );
    });
  });
}
