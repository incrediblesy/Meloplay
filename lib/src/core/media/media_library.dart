import 'package:flutter/services.dart';

/// Sort fields supported by [MediaLibrary.querySongs].
enum SongSortType {
  // ignore: constant_identifier_names
  TITLE,
  // ignore: constant_identifier_names
  ARTIST,
  // ignore: constant_identifier_names
  ALBUM,
  // ignore: constant_identifier_names
  DURATION,
  // ignore: constant_identifier_names
  DATE_ADDED,
  // ignore: constant_identifier_names
  SIZE,
  // ignore: constant_identifier_names
  DISPLAY_NAME,
}

/// Sort direction for media queries.
enum OrderType {
  // ignore: constant_identifier_names
  ASC_OR_SMALLER,
  // ignore: constant_identifier_names
  DESC_OR_GREATER,
}

/// Storage URI scope for media queries.
enum UriType {
  // ignore: constant_identifier_names
  EXTERNAL,
  // ignore: constant_identifier_names
  INTERNAL,
}

/// Artwork lookup entity type.
enum ArtworkType {
  // ignore: constant_identifier_names
  AUDIO,
  // ignore: constant_identifier_names
  ALBUM,
  // ignore: constant_identifier_names
  ARTIST,
  // ignore: constant_identifier_names
  GENRE,
  // ignore: constant_identifier_names
  PLAYLIST,
}

/// Output encoding format for [MediaLibrary.queryArtwork].
enum ArtworkFormat {
  // ignore: constant_identifier_names
  JPEG,
  // ignore: constant_identifier_names
  PNG,
}

/// Parent filter type for [MediaLibrary.queryAudiosFrom].
enum AudiosFromType {
  // ignore: constant_identifier_names
  ALBUM_ID,
  // ignore: constant_identifier_names
  ARTIST_ID,
  // ignore: constant_identifier_names
  GENRE_ID,
}

/// Search entity type for [MediaLibrary.queryWithFilters].
enum WithFiltersType {
  // ignore: constant_identifier_names
  AUDIOS,
  // ignore: constant_identifier_names
  ALBUMS,
  // ignore: constant_identifier_names
  ARTISTS,
  // ignore: constant_identifier_names
  GENRES,
}

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

bool? _asBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return null;
}

Map<String, dynamic> _normalizeMap(Map<dynamic, dynamic> info) =>
    Map<String, dynamic>.unmodifiable(
      info.map((k, v) => MapEntry(k.toString(), v)),
    );

/// Immutable audio track model parsed once from Android MediaStore columns.
class SongModel {
  SongModel(Map<dynamic, dynamic> info) : this._(_normalizeMap(info));

  SongModel._(Map<String, dynamic> map)
    : _info = map,
      id = _asInt(map['_id']) ?? 0,
      data = (map['_data'] ?? '').toString(),
      uri = map['_uri']?.toString(),
      displayName = (map['_display_name'] ?? '').toString(),
      displayNameWOExt = (map['_display_name_wo_ext'] ?? '').toString(),
      size = _asInt(map['_size']) ?? 0,
      album = map['album']?.toString(),
      albumId = _asInt(map['album_id']),
      artist = map['artist']?.toString(),
      artistId = _asInt(map['artist_id']),
      genre = map['genre']?.toString(),
      genreId = _asInt(map['genre_id']),
      composer = map['composer']?.toString(),
      dateAdded = _asInt(map['date_added']),
      dateModified = _asInt(map['date_modified']),
      duration = _asInt(map['duration']),
      title = (map['title'] ?? map['_display_name_wo_ext'] ?? '').toString(),
      track = _asInt(map['track']),
      fileExtension = (map['file_extension'] ?? '').toString(),
      isMusic = _asBool(map['is_music']),
      isAlarm = _asBool(map['is_alarm']),
      isNotification = _asBool(map['is_notification']),
      isPodcast = _asBool(map['is_podcast']),
      isRingtone = _asBool(map['is_ringtone']);

  final Map<String, dynamic> _info;

  final int id;
  final String data;
  final String? uri;
  final String displayName;
  final String displayNameWOExt;
  final int size;
  final String? album;
  final int? albumId;
  final String? artist;
  final int? artistId;
  final String? genre;
  final int? genreId;
  final String? composer;
  final int? dateAdded;
  final int? dateModified;
  final int? duration;
  final String title;
  final int? track;
  final String fileExtension;
  final bool? isMusic;
  final bool? isAlarm;
  final bool? isNotification;
  final bool? isPodcast;
  final bool? isRingtone;

  /// Raw MediaStore column map for Hive playlist & JSON backup serialization.
  Map<String, dynamic> get getMap => _info;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SongModel &&
          id == other.id &&
          data == other.data &&
          title == other.title;

  @override
  int get hashCode => Object.hash(id, data, title);
}

/// Immutable album model parsed once from Android MediaStore columns.
class AlbumModel {
  AlbumModel(Map<dynamic, dynamic> info) : this._(_normalizeMap(info));

  AlbumModel._(Map<String, dynamic> map)
    : _info = map,
      id = _asInt(map['_id']) ?? 0,
      album = (map['album'] ?? '<unknown>').toString(),
      artist = map['artist']?.toString(),
      artistId = _asInt(map['artist_id']),
      numOfSongs = _asInt(map['numsongs']) ?? 0;

  final Map<String, dynamic> _info;

  final int id;
  final String album;
  final String? artist;
  final int? artistId;
  final int numOfSongs;

  Map<String, dynamic> get getMap => _info;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlbumModel && id == other.id && numOfSongs == other.numOfSongs;

  @override
  int get hashCode => Object.hash(id, numOfSongs);
}

/// Immutable artist model parsed once from Android MediaStore columns.
class ArtistModel {
  ArtistModel(Map<dynamic, dynamic> info) : this._(_normalizeMap(info));

  ArtistModel._(Map<String, dynamic> map)
    : _info = map,
      id = _asInt(map['_id']) ?? 0,
      artist = (map['artist'] ?? '<unknown>').toString(),
      numberOfAlbums = _asInt(map['number_of_albums']),
      numberOfTracks = _asInt(map['number_of_tracks']);

  final Map<String, dynamic> _info;

  final int id;
  final String artist;
  final int? numberOfAlbums;
  final int? numberOfTracks;

  Map<String, dynamic> get getMap => _info;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ArtistModel &&
          id == other.id &&
          numberOfTracks == other.numberOfTracks;

  @override
  int get hashCode => Object.hash(id, numberOfTracks);
}

/// Immutable genre model parsed once from Android MediaStore columns.
class GenreModel {
  GenreModel(Map<dynamic, dynamic> info) : this._(_normalizeMap(info));

  GenreModel._(Map<String, dynamic> map)
    : _info = map,
      id = _asInt(map['_id']) ?? 0,
      genre = (map['name'] ?? '').toString(),
      numOfSongs = _asInt(map['num_of_songs']) ?? 0;

  final Map<String, dynamic> _info;

  final int id;
  final String genre;
  final int numOfSongs;

  Map<String, dynamic> get getMap => _info;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GenreModel && id == other.id && numOfSongs == other.numOfSongs;

  @override
  int get hashCode => Object.hash(id, numOfSongs);
}

/// Lightweight playlist model (for legacy compatibility).
class PlaylistModel {
  PlaylistModel(Map<dynamic, dynamic> info) : this._(_normalizeMap(info));

  PlaylistModel._(Map<String, dynamic> map)
    : _info = map,
      id = _asInt(map['_id']) ?? 0,
      playlist = (map['name'] ?? '').toString(),
      numOfSongs = _asInt(map['num_of_songs']) ?? 0;

  final Map<String, dynamic> _info;

  final int id;
  final String playlist;
  final int numOfSongs;

  Map<String, dynamic> get getMap => _info;
}

/// Backwards-compatible alias while callers gradually adopt [MediaLibrary].
typedef OnAudioQuery = MediaLibrary;

/// In-house Android MediaStore query client communicating over
/// `com.sy.meloplay/media_library` and `com.sy.meloplay/media_library_events`.
class MediaLibrary {
  static const MethodChannel _channel = MethodChannel(
    'com.sy.meloplay/media_library',
  );
  static const EventChannel _eventsChannel = EventChannel(
    'com.sy.meloplay/media_library_events',
  );

  Stream<void>? _onLibraryChanged;

  /// Broadcast stream emitting whenever Android's `MediaStore.Audio` changes
  /// (e.g. new music downloaded or deleted outside the app).
  Stream<void> get onLibraryChanged {
    _onLibraryChanged ??= _eventsChannel
        .receiveBroadcastStream()
        .map<void>((_) {})
        .handleError((_) {});
    return _onLibraryChanged!;
  }

  Future<bool> checkAndRequest({bool retryRequest = false}) async {
    final granted = await _channel.invokeMethod<bool>('checkAndRequest', {
      'retryRequest': retryRequest,
    });
    return granted ?? false;
  }

  Future<List<SongModel>> querySongs({
    SongSortType? sortType,
    OrderType? orderType,
    UriType? uriType,
    bool? ignoreCase,
    String? path,
  }) async {
    final raw = await _channel.invokeListMethod<dynamic>('querySongs', {
      'sortType': (sortType ?? SongSortType.TITLE).index,
      'orderType': (orderType ?? OrderType.ASC_OR_SMALLER).index,
    });
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(SongModel.new).toList();
  }

  Future<List<AlbumModel>> queryAlbums() async {
    final raw = await _channel.invokeListMethod<dynamic>('queryAlbums');
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(AlbumModel.new).toList();
  }

  Future<List<ArtistModel>> queryArtists() async {
    final raw = await _channel.invokeListMethod<dynamic>('queryArtists');
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(ArtistModel.new).toList();
  }

  Future<List<GenreModel>> queryGenres() async {
    final raw = await _channel.invokeListMethod<dynamic>('queryGenres');
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(GenreModel.new).toList();
  }

  Future<List<PlaylistModel>> queryPlaylists() async => const [];

  Future<List<SongModel>> queryAudiosFrom(
    AudiosFromType type,
    Object where,
  ) async {
    final raw = await _channel.invokeListMethod<dynamic>('queryAudiosFrom', {
      'type': type.index,
      'where': where,
    });
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(SongModel.new).toList();
  }

  /// Strongly-typed search helpers backed by native SQL `LIKE` queries.
  Future<List<SongModel>> searchSongs(String query) async {
    final raw = await queryWithFilters(query, WithFiltersType.AUDIOS);
    return raw.whereType<Map<dynamic, dynamic>>().map(SongModel.new).toList();
  }

  Future<List<AlbumModel>> searchAlbums(String query) async {
    final raw = await queryWithFilters(query, WithFiltersType.ALBUMS);
    return raw.whereType<Map<dynamic, dynamic>>().map(AlbumModel.new).toList();
  }

  Future<List<ArtistModel>> searchArtists(String query) async {
    final raw = await queryWithFilters(query, WithFiltersType.ARTISTS);
    return raw.whereType<Map<dynamic, dynamic>>().map(ArtistModel.new).toList();
  }

  Future<List<GenreModel>> searchGenres(String query) async {
    final raw = await queryWithFilters(query, WithFiltersType.GENRES);
    return raw.whereType<Map<dynamic, dynamic>>().map(GenreModel.new).toList();
  }

  Future<List<dynamic>> queryWithFilters(
    String withQuery,
    WithFiltersType withType,
  ) async {
    final raw = await _channel.invokeListMethod<dynamic>('queryWithFilters', {
      'query': withQuery,
      'type': withType.index,
    });
    return raw ?? const [];
  }

  Future<Uint8List?> queryArtwork(
    int id,
    ArtworkType type, {
    ArtworkFormat format = ArtworkFormat.JPEG,
    int size = 256,
    int quality = 90,
  }) async {
    return _channel.invokeMethod<Uint8List>('queryArtwork', {
      'id': id,
      'type': type.index,
      'format': format.index,
      'size': size,
      'quality': quality,
    });
  }
}
