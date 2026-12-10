part of 'backup_service.dart';

/// An older, newer, or unversioned exported file.
class UnsupportedBackupVersion implements Exception {
  const UnsupportedBackupVersion();
}

class BackupTooLarge extends FormatException {
  const BackupTooLarge() : super('Backup exceeds maximum size');
}

class BackupPayload {
  const BackupPayload({
    required this.tracks,
    required this.favoriteIds,
    required this.playCounts,
    required this.settings,
    required this.playlists,
    required this.listeningHistory,
    required this.lyrics,
    this.launcherIcon,
  });

  /// Keys are file-local references. Null identifies a track unavailable at export.
  final Map<String, BackupTrack?> tracks;
  final List<String> favoriteIds;
  final Map<String, int> playCounts;
  final Map<String, Object?> settings;
  final List<BackupPlaylist> playlists;
  final PortableListeningHistory listeningHistory;
  final Map<String, BackupLyrics> lyrics;
  final AppIconVariant? launcherIcon;

  Map<String, Object?> toJson() => {
    'version': BackupService.currentVersion,
    'tracks': tracks.map((key, track) => MapEntry(key, track?.toJson())),
    'favoriteIds': favoriteIds,
    'playCounts': playCounts,
    'settings': settings,
    'playlists': playlists.map((playlist) => playlist.toJson()).toList(),
    'listeningHistory': listeningHistory.toJson(),
    'lyrics': lyrics.map((key, entry) => MapEntry(key, entry.toJson())),
    'launcherIcon': launcherIcon?.id,
  };
}

class BackupTrack {
  const BackupTrack(this.title, this.artist, this.fileName, {this.durationMs});

  factory BackupTrack.fromSong(SongModel song) => BackupTrack(
    song.title,
    song.artist ?? '',
    BackupService._baseNameLower(song.data),
    durationMs: song.duration,
  );

  final String title;
  final String artist;
  final String fileName;
  final int? durationMs;

  Map<String, Object?> toJson() => {
    'title': title,
    'artist': artist,
    'fileName': fileName,
    'durationMs': durationMs,
  };
}

class BackupLyrics {
  const BackupLyrics({this.text, this.offsetMs});

  final String? text;
  final int? offsetMs;

  Map<String, Object?> toJson() => {'text': text, 'offsetMs': offsetMs};
}

class BackupPlaylist {
  const BackupPlaylist({
    required this.name,
    required this.trackRefs,
    this.description = '',
    this.isPinned = false,
    this.pinOrder = 0,
    this.smartDefinition,
    this.coverBytes,
  });

  final String name;
  final List<String> trackRefs;
  final String description;
  final bool isPinned;
  final int pinOrder;
  final SmartPlaylistDefinition? smartDefinition;
  final Uint8List? coverBytes;

  Map<String, Object?> toJson() => {
    'name': name,
    'trackRefs': trackRefs,
    'description': description,
    'isPinned': isPinned,
    'pinOrder': pinOrder,
    'smartDefinition': smartDefinition?.toJson(),
    'cover': coverBytes == null ? null : base64Encode(coverBytes!),
  };
}

class _BackupCodec {
  static const _maxTextLength = 4096;
  static const _maxLyricsLength = 1024 * 1024;
  static final _trackRefPattern = RegExp(r'^[1-9][0-9]{0,5}$');

  static String encodeBackup(BackupPayload payload) {
    final json = jsonEncode(payload.toJson());
    _checkSize(json);
    return json;
  }

  static BackupPayload decodeBackup(String rawJson) {
    _checkSize(rawJson);
    final json = _object(jsonDecode(rawJson), 'backup');
    final version = json['version'];
    if (version is! int || version != BackupService.currentVersion) {
      throw const UnsupportedBackupVersion();
    }

    final tracks = <String, BackupTrack?>{};
    for (final entry in _object(
      json['tracks'],
      'tracks',
      maxLength: BackupService.maxTrackMetadataEntries,
    ).entries) {
      if (!_trackRefPattern.hasMatch(entry.key)) _invalid('track reference');
      final raw = entry.value;
      if (raw == null) {
        tracks[entry.key] = null;
        continue;
      }
      final track = _object(raw, 'track');
      final file = _text(track['fileName'], 'file name');
      if (file.contains('/') || file.contains('\\')) _invalid('file name');
      tracks[entry.key] = BackupTrack(
        _text(track['title'], 'title'),
        _text(track['artist'], 'artist'),
        file,
        durationMs: track['durationMs'] == null
            ? null
            : _integer(track['durationMs'], 'track duration'),
      );
    }
    String reference(Object? value) {
      if (value is String && tracks.containsKey(value)) return value;
      _invalid('track reference');
    }

    final settings = _object(json['settings'], 'preferences');
    final checkedSettings = _BackupSettings.sanitizeSettings(settings);
    if (settings.length != checkedSettings.length) _invalid('preferences');

    final history = PortableListeningHistory.fromJson(json['listeningHistory']);
    for (final id in history.recentIds) {
      reference(id);
    }
    for (final counts in history.dailySongPlays.values) {
      for (final id in counts.keys) {
        reference(id);
      }
    }

    final playlists = <BackupPlaylist>[];
    var playlistTracks = 0;
    for (final raw in _list(
      json['playlists'],
      'playlists',
      BackupService.maxPlaylistsCount,
    )) {
      final item = _object(raw, 'playlist');
      final refs = _list(
        item['trackRefs'],
        'playlist tracks',
        BackupService.maxPlayCountsEntries,
      ).map(reference).toList();
      playlistTracks += refs.length;
      if (playlistTracks > BackupService.maxTrackMetadataEntries) {
        _invalid('playlist tracks');
      }
      final smart = item['smartDefinition'] == null
          ? null
          : _smartDefinition(item['smartDefinition']);
      final name = _text(item['name'], 'playlist name');
      final pinned = item['isPinned'];
      if (name.trim().isEmpty ||
          pinned is! bool ||
          (smart != null && refs.isNotEmpty)) {
        _invalid('playlist');
      }
      playlists.add(
        BackupPlaylist(
          name: name,
          trackRefs: refs,
          description: _text(
            item['description'],
            'playlist description',
            maxLength: 65536,
          ),
          isPinned: pinned,
          pinOrder: _integer(item['pinOrder'], 'pin order'),
          smartDefinition: smart,
          coverBytes: _decodeCover(item['cover']),
        ),
      );
    }

    final lyrics = <String, BackupLyrics>{};
    for (final entry in _object(
      json['lyrics'],
      'lyrics',
      maxLength: BackupService.maxPlayCountsEntries,
    ).entries) {
      final item = _object(entry.value, 'track lyrics');
      final text = item['text'];
      final offset = item['offsetMs'];
      if (text == null && offset == null) _invalid('track lyrics');
      lyrics[reference(entry.key)] = BackupLyrics(
        text: text == null
            ? null
            : _text(text, 'lyrics override', maxLength: _maxLyricsLength),
        offsetMs: offset == null
            ? null
            : _integer(offset, 'lyrics offset', min: -10000, max: 10000),
      );
    }

    final icon = json['launcherIcon'];
    if (icon != null &&
        !AppIconVariant.values.any((variant) => variant.id == icon)) {
      _invalid('launcher icon');
    }
    return BackupPayload(
      tracks: tracks,
      favoriteIds: _list(
        json['favoriteIds'],
        'favorites',
        BackupService.maxFavoritesCount,
      ).map(reference).toList(),
      playCounts: {
        for (final entry in _object(
          json['playCounts'],
          'play counts',
          maxLength: BackupService.maxPlayCountsEntries,
        ).entries)
          reference(entry.key): _integer(entry.value, 'play count'),
      },
      settings: checkedSettings,
      playlists: playlists,
      listeningHistory: history,
      lyrics: lyrics,
      launcherIcon: icon == null ? null : AppIconVariant.fromId(icon as String),
    );
  }

  static SmartPlaylistDefinition _smartDefinition(Object? raw) {
    final value = _object(raw, 'smart playlist');
    final rules = _list(
      value['rules'],
      'smart rules',
      SmartPlaylistDefinition.maxRules,
    );
    if (value['version'] is! int ||
        value['version'] != 1 ||
        value['matchMode'] is! String ||
        value['sortBy'] is! String ||
        (value['limit'] != null && value['limit'] is! int)) {
      _invalid('smart playlist');
    }
    for (final raw in rules) {
      final rule = _object(raw, 'smart rule');
      if (rule['field'] is! String ||
          rule['operator'] is! String ||
          rule['value'] is! String) {
        _invalid('smart rule');
      }
    }
    final result = SmartPlaylistDefinition.fromJson(value);
    if (!result.isValidDefinition) _invalid('smart playlist');
    return result;
  }

  static Uint8List? _decodeCover(Object? value) {
    if (value == null) return null;
    const maxLength = ((PlaylistCoverStorage.maxCoverBytes + 2) ~/ 3) * 4;
    final cover = base64Decode(_text(value, 'artwork', maxLength: maxLength));
    if (!PlaylistCoverStorage.hasValidImageBounds(cover)) _invalid('artwork');
    return cover;
  }

  static void _checkSize(String json) {
    if (json.length > BackupService.maxBackupBytes ||
        utf8.encode(json).length > BackupService.maxBackupBytes) {
      throw const BackupTooLarge();
    }
  }

  static Map<String, Object?> _object(
    Object? value,
    String field, {
    int? maxLength,
  }) {
    if (value is Map<String, Object?> &&
        (maxLength == null || value.length <= maxLength)) {
      return value;
    }
    _invalid(field);
  }

  static List<Object?> _list(Object? value, String field, int maxLength) {
    if (value is List<Object?> && value.length <= maxLength) return value;
    _invalid(field);
  }

  static String _text(
    Object? value,
    String field, {
    int maxLength = _maxTextLength,
  }) {
    if (value is String && value.length <= maxLength) return value;
    _invalid(field);
  }

  static int _integer(
    Object? value,
    String field, {
    int min = 0,
    int max = PortableListeningHistory.maxLifetimeValue,
  }) {
    if (value is int && value >= min && value <= max) return value;
    _invalid(field);
  }

  static Never _invalid(String field) =>
      throw FormatException('Invalid $field');
}
