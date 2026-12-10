import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/services/audio/playback_accounting.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_spool.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_transaction.dart';

import '../../../helpers/fake_storage.dart';

void main() {
  test(
    'eviction skips receipts referenced by live and restart retries',
    () async {
      final directory = await Directory.systemTemp.createTemp('receipt_pins');
      addTearDown(() => directory.delete(recursive: true));
      final storage = FakeAppStorage();
      final spool = PlaybackActivitySpool(directory: () async => directory);
      await spool.save(
        PlaybackActivity(
          id: 'spooled',
          songId: '1',
          seconds: 4,
          plays: 1,
          now: DateTime(2026, 12, 10),
        ),
      );
      final reopened = PlaybackActivitySpool(directory: () async => directory);
      reopened.pin('live');
      final transaction = PlaybackActivityTransaction(
        storage,
        protectedActivityIds: reopened.protectedIds,
      );
      const prefix = HiveBox.playbackReceiptPrefix;
      await storage.setValue('${prefix}live', true);
      await storage.setValue(HiveBox.pendingPlaybackJournalKey, {
        '${prefix}spooled': true,
      });
      for (
        var index = 0;
        index < PlaybackActivityTransaction.maxReceipts;
        index++
      ) {
        await storage.setValue('$prefix$index', index + 1);
      }

      await transaction.commit({'counter': 1}, activityId: 'new');
      expect(transaction.hasReceipt('live'), isTrue);
      expect(transaction.hasReceipt('spooled'), isTrue);
      expect(transaction.hasReceipt('0'), isFalse);
      expect(
        storage.keysWithPrefix(prefix),
        hasLength(PlaybackActivityTransaction.maxReceipts),
      );
      await transaction.commit({'counter': 2}, activityId: 'live');
      await reopened.replay(
        ({
          required activityId,
          required songId,
          required addedSeconds,
          required addedPlays,
          required now,
        }) => transaction.commit({'counter': 3}, activityId: activityId),
      );
      expect(storage.getNullable<int>('counter'), 1);
      reopened.unpin('live');
      await transaction.commit({'counter': 4}, activityId: 'another');
      await transaction.commit({'counter': 5}, activityId: 'latest');
      expect(transaction.hasReceipt('live'), isFalse);
      expect(transaction.hasReceipt('spooled'), isFalse);
    },
  );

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
