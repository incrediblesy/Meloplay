/// Presentation-facing preference contract; hides Hive key names and storage.
enum PreferenceKey {
  albumsSort,
  albumsGrid,
  artistsSort,
  artistsGrid,
  genresSort,
  foldersSort,
  songSortType,
  songOrderType,
  lyricsFontScale,
  lyricsCentered,
  searchHistory,
  onlineLyricsPolicy,
  autoUpdateCheck,
  homeSectionsOrder,
  homeHiddenSections,
  libraryTabsOrder,
  libraryHiddenTabs,
  seekBarShowRemaining,
}

abstract interface class AppPreferences {
  T? get<T>(PreferenceKey key);
  T getOrDefault<T>(PreferenceKey key, T fallback);
  Future<void> set(PreferenceKey key, Object? value);
  int? lyricsOffsetMs(int songId);
  Future<void> setLyricsOffsetMs(int songId, int? offsetMs);
}
