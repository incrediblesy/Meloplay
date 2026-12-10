import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';

/// Called only under the shared storage mutation coordinator. The journal
/// stores absolute target values, so replay after interruption is repeatable.
class PlaybackActivityTransaction {
  const PlaybackActivityTransaction(this.storage);

  static const int maxReceipts = 512;

  final AppStorage storage;

  bool hasReceipt(String id) {
    final value = storage.getNullable<Object>(
      '${HiveBox.playbackReceiptPrefix}$id',
    );
    return value == true || value is int;
  }

  Future<bool> recover() async {
    final values = storage.getNullable<Map<dynamic, dynamic>>(
      HiveBox.pendingPlaybackJournalKey,
    );
    if (values == null) return false;
    await storage.flush();
    await _apply(Map<String, Object?>.from(values));
    await _finish();
    return true;
  }

  Future<void> commit(Map<String, Object?> values, {String? activityId}) async {
    // Finish any prior interrupted activity before replacing its durable
    // journal. This keeps every outstanding receipt replayable across restart.
    await recover();
    if (activityId != null && hasReceipt(activityId)) return;
    final before = {
      for (final key in values.keys) key: storage.getNullable<Object>(key),
    };
    final changes = {
      ...values,
      if (activityId != null)
        '${HiveBox.playbackReceiptPrefix}$activityId':
            DateTime.now().millisecondsSinceEpoch,
    };
    await storage.setValue(HiveBox.pendingPlaybackJournalKey, changes);
    await storage.flush();
    try {
      await _apply(values);
    } catch (_) {
      // Restore coherent live reads on a handled failure. Keep the durable
      // journal so startup or the next mutation can finish the same activity.
      await _apply(before);
      rethrow;
    }
    if (activityId != null) {
      await storage.setValue(
        '${HiveBox.playbackReceiptPrefix}$activityId',
        DateTime.now().millisecondsSinceEpoch,
      );
    }
    await _finish();
    await _pruneReceipts(
      protectedReceipt: activityId == null
          ? null
          : '${HiveBox.playbackReceiptPrefix}$activityId',
    );
  }

  Future<void> _pruneReceipts({String? protectedReceipt}) async {
    final receipts = <({String key, int timestamp})>[];
    for (final key in storage.keysWithPrefix(HiveBox.playbackReceiptPrefix)) {
      if (key == protectedReceipt) continue;
      final value = storage.getNullable<Object>(key);
      receipts.add((
        key: key,
        // Legacy boolean receipts remain valid and are oldest for eviction.
        timestamp: value is int ? value : 0,
      ));
    }
    receipts.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final excess =
        receipts.length + (protectedReceipt == null ? 0 : 1) - maxReceipts;
    for (final receipt in receipts.take(excess > 0 ? excess : 0)) {
      await storage.deleteValue(receipt.key);
    }
    if (excess > 0) await storage.flush();
  }

  Future<void> _apply(Map<String, Object?> values) async {
    for (final entry in values.entries) {
      if (entry.value == null) {
        await storage.deleteValue(entry.key);
      } else {
        await storage.setValue(entry.key, entry.value);
      }
    }
  }

  Future<void> _finish() async {
    await storage.flush();
    await storage.deleteValue(HiveBox.pendingPlaybackJournalKey);
    await storage.flush();
  }
}
