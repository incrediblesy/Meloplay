import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/library/media_library_index.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';

/// Shared scan-filter policy used by Library and Search.
class LibraryFilterPolicy {
  const LibraryFilterPolicy._();

  static bool hasActiveFilters(AppStorage storage) {
    final minimumDuration = storage.getValue<int>(
      HiveBox.minSongDurationKey,
      defaultValue: 0,
    );
    final minimumSize = storage.getValue<int>(
      HiveBox.minSongSizeKey,
      defaultValue: 0,
    );
    final excludedFolders = storage.getValue<List<dynamic>>(
      HiveBox.excludedFoldersKey,
      defaultValue: const <dynamic>[],
    );
    return minimumDuration > 0 || minimumSize > 0 || excludedFolders.isNotEmpty;
  }

  static List<SongModel> apply(List<SongModel> songs, AppStorage storage) =>
      MediaLibraryIndex.applyFilters(songs, storage);
}
