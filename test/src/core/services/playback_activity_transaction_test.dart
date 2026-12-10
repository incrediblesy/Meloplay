import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_transaction.dart';

import '../../../helpers/fake_storage.dart';

void main() {
  test(
    'receipt retention is bounded and keeps newest idempotency receipts',
    () async {
      final storage = FakeAppStorage();
      final transaction = PlaybackActivityTransaction(storage);

      for (var index = 0; index < 600; index++) {
        await transaction.commit({
          'counter': index,
        }, activityId: 'activity-$index');
      }

      final receipts = storage.keysWithPrefix(HiveBox.playbackReceiptPrefix);
      expect(receipts, hasLength(PlaybackActivityTransaction.maxReceipts));
      expect(transaction.hasReceipt('activity-599'), isTrue);
      expect(transaction.hasReceipt('activity-0'), isFalse);
    },
  );
}
