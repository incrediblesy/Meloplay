class HiveBox {
  static const String boxName = 'myBox';

  static const String themeKey = 'theme';
  static const String themeModeKey = 'themeMode';
  static const String amoledBlackKey = 'amoledBlack';
  static const String dynamicColorKey = 'dynamicColor';
  static const String artworkColorKey = 'artworkColor';
  static const String localeKey = 'locale';

  static const String favoriteSongsKey = 'favoriteSongs';

  static const String lastPlayedPlaylistKey = 'lastPlayedPlaylist';
  static const String lastPlayedPositionMsKey = 'lastPlayedPositionMs';
  static const String lastPlayedTrackIdKey = 'lastPlayedTrackId';
  static const String recentlyPlayedSongsKey = 'recentlyPlayedSongs';
  static const String playCountsKey = 'playCounts';
  // static const int maxRecentlyPlayed = 50;

  static const String searchHistoryKey = 'searchHistory';

  static const String minSongDurationKey = 'minSongDuration';
  static const String minSongSizeKey = 'minSongSize';
  static const String excludedFoldersKey = 'excludedFolders';

  static const String songSortTypeKey = 'SongSortField';
  static const String songOrderTypeKey = 'songOrderType';
  static const String albumsSortKey = 'albumsSort';
  static const String albumsGridViewKey = 'albumsGridView';
  static const String artistsSortKey = 'artistsSort';
  static const String artistsGridViewKey = 'artistsGridView';
  static const String genresSortKey = 'genresSort';
  static const String foldersSortKey = 'foldersSort';
  static const String seekBarShowRemainingKey = 'seekBarShowRemaining';

  static const String shuffleModeKey = 'shuffleMode';
  static const String loopModeKey = 'loopMode';
  static const String skipSilenceKey = 'skipSilence';

  static const String equalizerEnabledKey = 'equalizerEnabled';
  static const String equalizerBandsKey = 'equalizerBands';
  static const String equalizerPresetKey = 'equalizerPreset';
  static const String equalizerCustomPresetsKey = 'equalizerCustomPresets';
  static const String batteryPromptShownKey = 'batteryPromptShown';

  static const String playlistsBox = 'playlists_box';
  static const String playlistSongsBox = 'playlist_songs_box';
  static const String counterKey = 'playlist_counter';

  /// User-preference keys that must remain synchronized with [BackupService].
  static const Set<String> backupPreferenceKeys = {
    themeKey,
    themeModeKey,
    amoledBlackKey,
    dynamicColorKey,
    artworkColorKey,
    localeKey,
    minSongDurationKey,
    minSongSizeKey,
    excludedFoldersKey,
    skipSilenceKey,
    equalizerEnabledKey,
    equalizerBandsKey,
    equalizerPresetKey,
    equalizerCustomPresetsKey,
    albumsSortKey,
    albumsGridViewKey,
    artistsSortKey,
    artistsGridViewKey,
    genresSortKey,
    foldersSortKey,
    seekBarShowRemainingKey,
  };
}
