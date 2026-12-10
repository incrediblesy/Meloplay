import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/features/home/presentation/widgets/library_tabs_sheet.dart';

import '../../../../helpers/fake_storage.dart';

void main() {
  group('Library tab customization (U03)', () {
    test('resolveVisibleLibraryTabs respects persisted order, hidden tabs, unknown IDs, and keeps at least 1 tab', () async {
      final storage = FakeAppStorage();
      expect(resolveVisibleLibraryTabs(storage), defaultLibraryTabOrder);

      await storage.setValue(HiveBox.libraryTabsOrderKey, [
        'albums',
        'unknownFutureTab',
        'songs',
        'folders',
      ]);
      await storage.setValue(HiveBox.libraryHiddenTabsKey, ['genres']);

      expect(resolveVisibleLibraryTabs(storage), [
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
      expect(resolveVisibleLibraryTabs(storage), defaultLibraryTabOrder);
    });
  });
}
