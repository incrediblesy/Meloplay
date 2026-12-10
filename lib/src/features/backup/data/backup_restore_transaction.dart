import 'package:meloplay/src/features/appearance/data/app_icon_service.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_cover_storage.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';

/// Durable pre-restore snapshot, used under the shared mutation coordinator.
class BackupRestoreTransaction {
  const BackupRestoreTransaction(
    this.storage,
    this.playlists, {
    this.writeLauncherIcon = AppIconService.setIcon,
  });

  final AppStorage storage;
  final PlaylistDB playlists;
  final Future<bool> Function(AppIconVariant) writeLauncherIcon;

  Future<void> begin(
    Iterable<String> keys, {
    AppIconVariant? launcherIcon,
  }) async {
    await storage.setValue(HiveBox.pendingRestoreJournalKey, {
      'storage': {
        for (final key in keys) key: storage.getNullable<Object>(key),
      },
      'playlistSnapshot': await playlists.exportRawSnapshotUnlocked(),
      if (launcherIcon != null) 'launcherIcon': launcherIcon.id,
    });
    await storage.flush();
  }

  Future<void> trackCover(String path) async {
    final journal = Map<String, Object?>.from(
      storage.getNullable<Map<dynamic, dynamic>>(
        HiveBox.pendingRestoreJournalKey,
      )!,
    );
    final previous = journal['newCovers'] as List<Object?>? ?? const [];
    journal['newCovers'] = [...previous, path];
    await storage.setValue(HiveBox.pendingRestoreJournalKey, journal);
    await storage.flush();
  }

  Future<void> commit() async {
    await playlists.flushRestoreWrites();
    await storage.flush();
    await storage.deleteValue(HiveBox.pendingRestoreJournalKey);
    await storage.flush();
  }

  Future<bool> recover() async {
    final raw = storage.getNullable<Object>(HiveBox.pendingRestoreJournalKey);
    if (raw == null) return false;
    if (raw is! Map) {
      throw StateError('Invalid local restore journal');
    }

    final previousStorage = raw['storage'];
    final snapshot = raw['playlistSnapshot'];
    if (previousStorage is! Map || snapshot is! Map) {
      throw StateError('Invalid local restore journal');
    }

    await playlists.init();
    for (final entry in previousStorage.entries) {
      final key = entry.key.toString();
      if (entry.value == null) {
        await storage.deleteValue(key);
      } else {
        await storage.setValue(key, entry.value);
      }
    }

    await playlists.restoreRawSnapshotUnlocked(
      Map<String, dynamic>.from(snapshot),
    );
    if (raw['launcherIcon'] case final String icon) {
      if (!await writeLauncherIcon(AppIconVariant.fromId(icon))) {
        throw StateError('Could not recover launcher icon');
      }
    }
    final covers = raw['newCovers'];
    if (covers is List) {
      final active = (await playlists.getPlaylists()).map((p) => p.coverPath);
      for (final path in covers.whereType<String>()) {
        await PlaylistCoverStorage.deleteIfUnreferenced(
          path,
          activeCoverPaths: active,
        );
        await PlaylistCoverStorage.deleteIfUnreferenced(
          '$path.tmp',
          activeCoverPaths: active,
        );
      }
    }
    await commit();
    return true;
  }
}
