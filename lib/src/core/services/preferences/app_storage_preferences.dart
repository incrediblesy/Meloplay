import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';

/// Default [AppPreferences] backed by the Hive [AppStorage] box.
class AppStoragePreferences implements AppPreferences {
  const AppStoragePreferences(this._storage);

  final AppStorage _storage;

  static String _hiveKey(PreferenceKey key) => switch (key) {
    PreferenceKey.albumsSort => HiveBox.albumsSortKey,
    PreferenceKey.albumsGrid => HiveBox.albumsGridViewKey,
    PreferenceKey.artistsSort => HiveBox.artistsSortKey,
    PreferenceKey.artistsGrid => HiveBox.artistsGridViewKey,
    PreferenceKey.genresSort => HiveBox.genresSortKey,
    PreferenceKey.foldersSort => HiveBox.foldersSortKey,
    PreferenceKey.songSortType => HiveBox.songSortTypeKey,
    PreferenceKey.songOrderType => HiveBox.songOrderTypeKey,
    PreferenceKey.lyricsFontScale => HiveBox.lyricsFontScaleKey,
    PreferenceKey.lyricsCentered => HiveBox.lyricsCenteredKey,
    PreferenceKey.searchHistory => HiveBox.searchHistoryKey,
    PreferenceKey.onlineLyricsPolicy => HiveBox.onlineLyricsPolicyKey,
    PreferenceKey.autoUpdateCheck => HiveBox.autoUpdateCheckKey,
    PreferenceKey.homeSectionsOrder => HiveBox.homeSectionsOrderKey,
    PreferenceKey.homeHiddenSections => HiveBox.homeHiddenSectionsKey,
    PreferenceKey.libraryTabsOrder => HiveBox.libraryTabsOrderKey,
    PreferenceKey.libraryHiddenTabs => HiveBox.libraryHiddenTabsKey,
    PreferenceKey.seekBarShowRemaining => HiveBox.seekBarShowRemainingKey,
  };

  @override
  T? get<T>(PreferenceKey key) => _storage.getNullable<T>(_hiveKey(key));

  @override
  T getOrDefault<T>(PreferenceKey key, T fallback) =>
      _storage.getValue<T>(_hiveKey(key), defaultValue: fallback);

  @override
  Future<void> set(PreferenceKey key, Object? value) =>
      _storage.setValue(_hiveKey(key), value);

  @override
  int? lyricsOffsetMs(int songId) =>
      _storage.getNullable<int>('${HiveBox.lyricsOffsetPrefix}$songId');

  @override
  Future<void> setLyricsOffsetMs(int songId, int? offsetMs) {
    final key = '${HiveBox.lyricsOffsetPrefix}$songId';
    return offsetMs == null
        ? _storage.deleteValue(key)
        : _storage.setValue(key, offsetMs);
  }
}
