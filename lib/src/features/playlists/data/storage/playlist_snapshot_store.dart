import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';

/// Local recovery snapshots for playlists, including unavailable track IDs.
/// The caller owns the transaction and artwork lifecycle.
class PlaylistSnapshotStore {
  const PlaylistSnapshotStore(
    this._playlists,
    this._membership,
    this._readSongIds,
  );

  final Box<dynamic> _playlists;
  final Box<dynamic> _membership;
  final List<int> Function(int) _readSongIds;

  /// Exports a complete raw snapshot of playlist metadata, stable IDs,
  /// counter, smart rules, descriptions, pin order, artwork paths, and raw
  /// track membership IDs (including currently-unavailable/offline tracks).
  ///
  /// Must be called inside a storage coordinator exclusive transaction.
  Future<Map<String, dynamic>> exportRawSnapshotUnlocked() async {
    final counter = (_playlists.get(HiveBox.counterKey) as num?)?.toInt() ?? 0;
    final records = <Map<String, dynamic>>[];
    for (final key in _playlists.keys) {
      if (key is! int) continue;
      final raw = _playlists.get(key);
      if (raw is! Map) continue;
      records.add({
        'id': key,
        'data': _deepCopyMap(raw),
        'songIds': _readSongIds(key),
      });
    }
    records.sort((a, b) => (a['id'] as int).compareTo(b['id'] as int));
    return <String, dynamic>{'counter': counter, 'records': records};
  }

  Future<void> flushRestoreWrites() async {
    await _playlists.flush();
    await _membership.flush();
  }

  /// Restores a local snapshot produced by [exportRawSnapshotUnlocked]
  /// without deleting any cover artwork files on disk.
  ///
  /// Must be called inside a storage coordinator exclusive transaction.
  Future<void> restoreRawSnapshotUnlocked(Map<String, dynamic> snapshot) async {
    // Clear all existing playlist records and song lists without touching files.
    final intKeys = _playlists.keys.whereType<int>().toList();
    for (final key in intKeys) {
      await _playlists.delete(key);
    }
    await _membership.clear();

    var maxId = 0;
    final records = snapshot['records'];
    if (records is List) {
      for (final rec in records.whereType<Map<dynamic, dynamic>>()) {
        final id = (rec['id'] as num?)?.toInt();
        final rawData = rec['data'];
        if (id == null || id <= 0 || rawData is! Map) continue;
        if (id > maxId) maxId = id;
        final data = _deepCopyMap(rawData);
        final rawSongIds = rec['songIds'];
        final songIds = rawSongIds is List
            ? rawSongIds.whereType<num>().map((e) => e.toInt()).toList()
            : <int>[];
        await _playlists.put(id, data);
        if (songIds.isNotEmpty) {
          await _membership.put(id.toString(), songIds);
        }
      }
    }

    final snapshotCounter = (snapshot['counter'] as num?)?.toInt() ?? maxId;
    final restoredCounter = snapshotCounter > maxId ? snapshotCounter : maxId;
    await _playlists.put(HiveBox.counterKey, restoredCounter);
  }

  static Map<String, dynamic> _deepCopyMap(Map<dynamic, dynamic> source) {
    final result = <String, dynamic>{};
    source.forEach((k, v) {
      result[k.toString()] = _deepCopyValue(v);
    });
    return result;
  }

  static dynamic _deepCopyValue(dynamic value) {
    if (value is Map) return _deepCopyMap(value);
    if (value is List) return value.map(_deepCopyValue).toList();
    return value;
  }
}
