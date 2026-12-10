import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';

/// Called only under the shared storage mutation coordinator. The journal
/// stores absolute target values, so replay after interruption is repeatable.
class PlaybackActivityTransaction {
  const PlaybackActivityTransaction(this.storage);

  final AppStorage storage;

  bool hasReceipt(String id) =>
      storage.getNullable<bool>('${HiveBox.playbackReceiptPrefix}$id') == true;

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
    final before = {
      for (final key in values.keys) key: storage.getNullable<Object>(key),
    };
    final changes = {
      ...values,
      if (activityId != null)
        '${HiveBox.playbackReceiptPrefix}$activityId': true,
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
        true,
      );
    }
    await _finish();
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
