import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';

/// Called only under the shared storage mutation coordinator. The journal
/// stores absolute target values, so replay after interruption is repeatable.
class PlaybackActivityTransaction {
  const PlaybackActivityTransaction(this.storage, {this.protectedActivityIds});

  static const int maxReceipts = 512;

  final AppStorage storage;
  final Future<Set<String>> Function()? protectedActivityIds;

  bool hasReceipt(String id) {
    final value = storage.getNullable<Object>(
      '${HiveBox.playbackReceiptPrefix}$id',
    );
    return value == true || value is int;
  }

  Future<bool> recover() async {
    final values = storage.getNullable<Object>(
      HiveBox.pendingPlaybackJournalKey,
    );
    if (values == null) return false;
    if (values is! Map) throw StateError('Invalid playback journal');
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
    await _pruneReceipts(reserveReceipt: activityId != null);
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
        changes['${HiveBox.playbackReceiptPrefix}$activityId'],
      );
    }
    await _finish();
  }

  Future<void> _pruneReceipts({required bool reserveReceipt}) async {
    final keys = storage.keysWithPrefix(HiveBox.playbackReceiptPrefix).toList();
    final excess = keys.length + (reserveReceipt ? 1 : 0) - maxReceipts;
    if (excess <= 0) return;
    final protected = await protectedActivityIds?.call() ?? const <String>{};
    final receipts = <({String key, int timestamp})>[];
    for (final key in keys) {
      if (protected.contains(
        key.substring(HiveBox.playbackReceiptPrefix.length),
      )) {
        continue;
      }
      final value = storage.getNullable<Object>(key);
      receipts.add((
        key: key,
        // Legacy boolean receipts remain valid and are oldest for eviction.
        timestamp: value is int ? value : 0,
      ));
    }
    receipts.sort((a, b) {
      final byTime = a.timestamp.compareTo(b.timestamp);
      return byTime == 0 ? a.key.compareTo(b.key) : byTime;
    });
    for (final receipt in receipts.take(excess)) {
      await storage.deleteValue(receipt.key);
    }
    await storage.flush();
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
