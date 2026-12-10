part of 'backup_service.dart';

/// Builds a portable backup while the caller holds the storage transaction.
class _BackupExporter {
  const _BackupExporter(
    this._storage,
    this._playlistDb,
    this._loadLibrarySongs,
    this._readLauncherIcon, {
    required List<String> Function(String) readIds,
    required Map<String, int> Function(String) readCounts,
    required Map<String, BackupLyrics> Function() readLocalLyrics,
  }) : _readIds = readIds,
       _readCounts = readCounts,
       _readLocalLyrics = readLocalLyrics;

  final AppStorage _storage;
  final PlaylistDB _playlistDb;
  final Future<List<SongModel>> Function() _loadLibrarySongs;
  final Future<AppIconVariant?> Function() _readLauncherIcon;

  final List<String> Function(String) _readIds;
  final Map<String, int> Function(String) _readCounts;
  final Map<String, BackupLyrics> Function() _readLocalLyrics;

  Future<String> export() async {
    final references = <String, String>{};

    String reference(String id) => references.putIfAbsent(id, () {
      if (references.length >= BackupService.maxTrackMetadataEntries) {
        throw const FormatException('Too many track references');
      }
      return '${references.length + 1}';
    });

    final favorites = _readIds(HiveBox.favoriteSongsKey)
        .map(reference)
        .toList();
    final playCounts = {
      for (final entry in _readCounts(HiveBox.playCountsKey).entries)
        reference(entry.key): entry.value,
    };
    final history = ListeningHistoryStorage(_storage);
    final lifetime = history.lifetime();
    final daily = history.daily ?? const {};
    final dailySongPlays = <String, Map<String, int>>{
      for (final day in (history.dailySongPlays ?? const {}).entries)
        day.key.toString(): {
          for (final entry in BackupService._intMap(day.value).entries)
            reference(entry.key): entry.value,
        },
    };
    final recent = _readIds(HiveBox.recentlyPlayedSongsKey)
        .map(reference)
        .toList();

    final localLyrics = _readLocalLyrics();
    final lyrics = {
      for (final entry in localLyrics.entries)
        reference(entry.key): entry.value,
    };
    final playlists = <BackupPlaylist>[];
    var artworkBytes = 0;
    for (final playlist in await _playlistDb.getPlaylists()) {
      final cover = await PlaylistCoverStorage.readManagedCover(
        playlist.coverPath,
      );
      if (cover != null &&
          !await PlaylistCoverStorage.validateCoverBytes(cover)) {
        throw const FormatException('Invalid stored playlist artwork');
      }
      artworkBytes += cover?.length ?? 0;
      if (artworkBytes > BackupService.maxBackupBytes * 3 ~/ 4) {
        throw const BackupTooLarge();
      }
      if (playlist.isSmart && playlist.smartDefinition == null) {
        throw const FormatException('Missing stored smart playlist definition');
      }
      playlists.add(
        BackupPlaylist(
          name: playlist.playlist,
          trackRefs: playlist.isSmart
              ? const []
              : _playlistDb
                    .getStoredSongIds(playlist.id)
                    .map((id) => reference('$id'))
                    .toList(),
          description: playlist.description,
          isPinned: playlist.isPinned,
          pinOrder: playlist.pinOrder,
          smartDefinition: playlist.smartDefinition,
          coverBytes: cover,
        ),
      );
    }

    final tracks = <String, BackupTrack?>{
      for (final reference in references.values) reference: null,
    };
    if (references.isNotEmpty) {
      for (final song in await _loadLibrarySongs()) {
        if (references['${song.id}'] case final String ref) {
          tracks[ref] = BackupTrack.fromSong(song);
        }
      }
    }

    final json = BackupService.encodeBackup(
      BackupPayload(
        tracks: tracks,
        favoriteIds: favorites,
        playCounts: playCounts,
        settings: {
          for (final key in BackupService.allowedSettingsKeys)
            if (_storage.getNullable<Object>(key) case final Object value)
              key: value
            else if (key == HiveBox.customSeedColorKey)
              key: null,
        },
        playlists: playlists,
        listeningHistory: PortableListeningHistory.fromJson({
          'lifetimeSeconds': lifetime.seconds,
          'lifetimePlays': math.max(
            lifetime.plays,
            BackupService._totalPlays(playCounts),
          ),
          'daily': daily,
          'dailySongPlays': dailySongPlays,
          'recentIds': recent,
        }),
        lyrics: lyrics,
        launcherIcon: await _readLauncherIcon(),
      ),
    );
    BackupService.decodeBackup(
      json,
    ); // Never export a file that cannot be imported.
    return json;
  }
}
