part of 'backup_service.dart';

class _BackupSettings {
  static const Set<String> _boolSettingKeys = {
    HiveBox.amoledBlackKey,
    HiveBox.dynamicColorKey,
    HiveBox.artworkColorKey,
    HiveBox.playerBackgroundSolidKey,
    HiveBox.floatingMiniPlayerKey,
    HiveBox.showMiniPlayerQueueKey,
    HiveBox.lyricsCenteredKey,
    HiveBox.compactDensityKey,
    HiveBox.reducedMotionKey,
    HiveBox.autoUpdateCheckKey,
    HiveBox.shuffleModeKey,
    HiveBox.skipSilenceKey,
    HiveBox.equalizerEnabledKey,
    HiveBox.albumsGridViewKey,
    HiveBox.artistsGridViewKey,
    HiveBox.seekBarShowRemainingKey,
  };

  static const Set<String> _stringSettingKeys = {
    HiveBox.themeKey,
    HiveBox.equalizerPresetKey,
  };

  static final _indexedSettings = {
    HiveBox.themeModeKey: 3,
    HiveBox.albumsSortKey: 4,
    HiveBox.artistsSortKey: 3,
    HiveBox.genresSortKey: 3,
    HiveBox.foldersSortKey: 3,
    HiveBox.songSortTypeKey: SongSortField.values.length,
    HiveBox.songOrderTypeKey: SortOrder.values.length,
    HiveBox.loopModeKey: 3,
  };

  static const Set<String> _nonNegIntSettingKeys = {
    HiveBox.minSongDurationKey,
    HiveBox.minSongSizeKey,
  };

  /// Validates and filters imported settings against the known schema so
  /// malformed types or out-of-range values can never corrupt Hive storage.
  static Map<String, dynamic> sanitizeSettings(Map<String, dynamic> raw) {
    final clean = <String, dynamic>{};
    for (final entry in raw.entries) {
      final key = entry.key;
      final value = entry.value;
      if (!HiveBox.backupPreferenceKeys.contains(key)) continue;

      if (key == HiveBox.localeKey) {
        if (value is String && const {'en', 'ru', 'uz', 'es'}.contains(value)) {
          clean[key] = value;
        }
      } else if (_boolSettingKeys.contains(key)) {
        if (value is bool) clean[key] = value;
      } else if (_stringSettingKeys.contains(key)) {
        if (value is String && value.length <= 128) clean[key] = value;
      } else if (_indexedSettings[key] case final int length) {
        if (value is int && value >= 0 && value < length) clean[key] = value;
      } else if (_nonNegIntSettingKeys.contains(key)) {
        if (value is int && value >= 0 && value <= 100000000) {
          clean[key] = value;
        }
      } else if (key == HiveBox.customSeedColorKey) {
        if (value == null ||
            (value is int && value >= 0 && value <= 0xFFFFFFFF)) {
          clean[key] = value;
        }
      } else if (key == HiveBox.playerStyleKey) {
        if (value is String &&
            (value == 'classic' ||
                value == 'immersive' ||
                value == 'minimal' ||
                value == 'vinyl')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.densityLevelKey) {
        if (value is String &&
            (value == 'compact' ||
                value == 'comfortable' ||
                value == 'spacious')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.playerBackgroundIntensityKey) {
        if (value is num && value.isFinite && value >= 0.0 && value <= 1.0) {
          clean[key] = value.toDouble();
        }
      } else if (key == HiveBox.homeSectionsOrderKey ||
          key == HiveBox.homeHiddenSectionsKey ||
          key == HiveBox.libraryTabsOrderKey ||
          key == HiveBox.libraryHiddenTabsKey) {
        if (value is List &&
            value.length <= 20 &&
            value.every((e) => e is String && e.length <= 64)) {
          clean[key] = List<String>.from(value);
        }
      } else if (key == HiveBox.startupDestinationKey) {
        if (value is String && (value == 'library' || value == 'home')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.lyricsFontScaleKey) {
        if (value is num && value.isFinite && value >= 0.8 && value <= 1.5) {
          clean[key] = value.toDouble();
        }
      } else if (key == HiveBox.onlineLyricsPolicyKey) {
        if (value is String &&
            (value == 'off' || value == 'manual' || value == 'automatic')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.replayGainModeKey) {
        if (value is String &&
            (value == 'off' || value == 'track' || value == 'album')) {
          clean[key] = value;
        }
      } else if (key == HiveBox.excludedFoldersKey) {
        if (value is List &&
            value.length <= 1000 &&
            value.every((e) => e is String && e.length <= 512)) {
          clean[key] = List<String>.from(value);
        }
      } else if (key == HiveBox.equalizerBandsKey) {
        if (value is List &&
            value.length <= 16 &&
            value.every((e) => e is num && e.isFinite && e >= -24 && e <= 24)) {
          clean[key] = value.map((e) => (e as num).toDouble()).toList();
        }
      } else if (key == HiveBox.equalizerCustomPresetsKey) {
        if (value is Map && value.length <= 100) {
          final validPresets = <String, List<double>>{};
          for (final p in value.entries) {
            if (p.key is String &&
                (p.key as String).trim().isNotEmpty &&
                (p.key as String).length <= 64 &&
                p.value is List &&
                (p.value as List).length <= 16 &&
                (p.value as List).every(
                  (v) => v is num && v.isFinite && v >= -24 && v <= 24,
                )) {
              validPresets[p.key as String] = (p.value as List)
                  .map((v) => (v as num).toDouble())
                  .toList();
            }
          }
          if (validPresets.length == value.length) clean[key] = validPresets;
        }
      }
    }
    return clean;
  }
}
