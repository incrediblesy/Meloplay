class HiveBox {
  static const String boxName = 'myBox';

  static const String themeKey = 'theme';
  static const String themeModeKey = 'themeMode';
  static const String amoledBlackKey = 'amoledBlack';
  static const String dynamicColorKey = 'dynamicColor';
  static const String artworkColorKey = 'artworkColor';
  static const String customSeedColorKey = 'customSeedColor';
  static const String playerBackgroundSolidKey = 'playerBackgroundSolid';
  static const String playerStyleKey = 'playerStyle';
  static const String floatingMiniPlayerKey = 'floatingMiniPlayer';
  static const String showMiniPlayerQueueKey = 'showMiniPlayerQueue';
  static const String startupDestinationKey = 'startupDestination';
  static const String lyricsFontScaleKey = 'lyricsFontScale';
  static const String lyricsCenteredKey = 'lyricsCentered';
  static const String lyricsOverridePrefix = 'user_lyrics_override_';
  static const String lyricsOffsetPrefix = 'lyrics_offset_ms_';
  static const String onlineLyricsPolicyKey = 'onlineLyricsPolicy';
  static const String compactDensityKey = 'compactDensity';
  static const String densityLevelKey = 'densityLevel';
  static const String playerBackgroundIntensityKey =
      'playerBackgroundIntensity';
  static const String reducedMotionKey = 'reducedMotion';
  static const String localeKey = 'locale';
  static const String autoUpdateCheckKey = 'autoUpdateCheck';
  static const String homeSectionsOrderKey = 'homeSectionsOrder';
  static const String homeHiddenSectionsKey = 'homeHiddenSections';
  static const String libraryTabsOrderKey = 'libraryTabsOrder';
  static const String libraryHiddenTabsKey = 'libraryHiddenTabs';

  static const String favoriteSongsKey = 'favoriteSongs';

  static const String lastPlayedPlaylistKey = 'lastPlayedPlaylist';
  static const String lastPlayedPositionMsKey = 'lastPlayedPositionMs';
  static const String lastPlayedTrackIdKey = 'lastPlayedTrackId';
  static const String lastPlayedCheckpointKey = 'lastPlayedCheckpoint';
  static const String recentlyPlayedSongsKey = 'recentlyPlayedSongs';
  static const String playCountsKey = 'playCounts';
  static const String listeningStatsKey = 'listeningStats';
  static const String dailySongPlaysKey = 'dailySongPlays';
  static const String lifetimeListeningSecondsKey = 'lifetimeListeningSeconds';
  static const String lifetimeListeningPlaysKey = 'lifetimeListeningPlays';
  static const String pendingPlaybackJournalKey = 'pendingPlaybackJournal';
  static const String playbackReceiptPrefix = 'playbackReceipt:';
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
  static const String replayGainModeKey = 'replayGainMode';

  static const String equalizerEnabledKey = 'equalizerEnabled';
  static const String equalizerBandsKey = 'equalizerBands';
  static const String equalizerPresetKey = 'equalizerPreset';
  static const String equalizerCustomPresetsKey = 'equalizerCustomPresets';
  static const String batteryPromptShownKey = 'batteryPromptShown';

  static const String playlistsBox = 'playlists_box';
  static const String playlistSongsBox = 'playlist_songs_box';
  static const String counterKey = 'playlist_counter';
  static const String pendingRestoreJournalKey = 'pendingRestoreJournal';

  /// User-preference keys that must remain synchronized with [BackupService].
  static const Set<String> backupPreferenceKeys = {
    themeKey,
    themeModeKey,
    amoledBlackKey,
    dynamicColorKey,
    artworkColorKey,
    customSeedColorKey,
    playerBackgroundSolidKey,
    playerStyleKey,
    floatingMiniPlayerKey,
    showMiniPlayerQueueKey,
    startupDestinationKey,
    lyricsFontScaleKey,
    lyricsCenteredKey,
    onlineLyricsPolicyKey,
    compactDensityKey,
    densityLevelKey,
    playerBackgroundIntensityKey,
    reducedMotionKey,
    localeKey,
    autoUpdateCheckKey,
    homeSectionsOrderKey,
    homeHiddenSectionsKey,
    libraryTabsOrderKey,
    libraryHiddenTabsKey,
    minSongDurationKey,
    minSongSizeKey,
    excludedFoldersKey,
    shuffleModeKey,
    loopModeKey,
    skipSilenceKey,
    replayGainModeKey,
    equalizerEnabledKey,
    equalizerBandsKey,
    equalizerPresetKey,
    equalizerCustomPresetsKey,
    albumsSortKey,
    songSortTypeKey,
    songOrderTypeKey,
    albumsGridViewKey,
    artistsSortKey,
    artistsGridViewKey,
    genresSortKey,
    foldersSortKey,
    seekBarShowRemainingKey,
  };
}
