import 'package:flutter/services.dart';

/// Sort fields supported by [OnAudioQuery.querySongs].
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

/// Output encoding format for [OnAudioQuery.queryArtwork].
enum ArtworkFormat {
  // ignore: constant_identifier_names
  JPEG,
  // ignore: constant_identifier_names
  PNG,
}

/// Parent filter type for [OnAudioQuery.queryAudiosFrom].
enum AudiosFromType {
  // ignore: constant_identifier_names
  ALBUM_ID,
  // ignore: constant_identifier_names
  ARTIST_ID,
  // ignore: constant_identifier_names
  GENRE_ID,
}

/// Search entity type for [OnAudioQuery.queryWithFilters].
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

/// Audio track model backed by Android MediaStore column map.
class SongModel {
  SongModel(Map<dynamic, dynamic> info)
    : _info = Map<String, dynamic>.from(
        info.map((k, v) => MapEntry(k.toString(), v)),
      );

  final Map<String, dynamic> _info;

  Map<String, dynamic> get getMap => _info;

  int get id => _asInt(_info['_id']) ?? 0;
  String get data => (_info['_data'] ?? '').toString();
  String? get uri => _info['_uri']?.toString();
  String get displayName => (_info['_display_name'] ?? '').toString();
  String get displayNameWOExt => (_info['_display_name_wo_ext'] ?? '').toString();
  int get size => _asInt(_info['_size']) ?? 0;
  String? get album => _info['album']?.toString();
  int? get albumId => _asInt(_info['album_id']);
  String? get artist => _info['artist']?.toString();
  int? get artistId => _asInt(_info['artist_id']);
  String? get genre => _info['genre']?.toString();
  int? get genreId => _asInt(_info['genre_id']);
  String? get composer => _info['composer']?.toString();
  int? get dateAdded => _asInt(_info['date_added']);
  int? get dateModified => _asInt(_info['date_modified']);
  int? get duration => _asInt(_info['duration']);
  String get title => (_info['title'] ?? displayNameWOExt).toString();
  int? get track => _asInt(_info['track']);
  String get fileExtension => (_info['file_extension'] ?? '').toString();
  bool? get isMusic => _asBool(_info['is_music']);
  bool? get isAlarm => _asBool(_info['is_alarm']);
  bool? get isNotification => _asBool(_info['is_notification']);
  bool? get isPodcast => _asBool(_info['is_podcast']);
  bool? get isRingtone => _asBool(_info['is_ringtone']);
}

/// Album model backed by Android MediaStore column map.
class AlbumModel {
  AlbumModel(Map<dynamic, dynamic> info)
    : _info = Map<String, dynamic>.from(
        info.map((k, v) => MapEntry(k.toString(), v)),
      );

  final Map<String, dynamic> _info;

  Map<String, dynamic> get getMap => _info;

  int get id => _asInt(_info['_id']) ?? 0;
  String get album => (_info['album'] ?? '<unknown>').toString();
  String? get artist => _info['artist']?.toString();
  int? get artistId => _asInt(_info['artist_id']);
  int get numOfSongs => _asInt(_info['numsongs']) ?? 0;
}

/// Artist model backed by Android MediaStore column map.
class ArtistModel {
  ArtistModel(Map<dynamic, dynamic> info)
    : _info = Map<String, dynamic>.from(
        info.map((k, v) => MapEntry(k.toString(), v)),
      );

  final Map<String, dynamic> _info;

  Map<String, dynamic> get getMap => _info;

  int get id => _asInt(_info['_id']) ?? 0;
  String get artist => (_info['artist'] ?? '<unknown>').toString();
  int? get numberOfAlbums => _asInt(_info['number_of_albums']);
  int? get numberOfTracks => _asInt(_info['number_of_tracks']);
}

/// Genre model backed by Android MediaStore column map.
class GenreModel {
  GenreModel(Map<dynamic, dynamic> info)
    : _info = Map<String, dynamic>.from(
        info.map((k, v) => MapEntry(k.toString(), v)),
      );

  final Map<String, dynamic> _info;

  Map<String, dynamic> get getMap => _info;

  int get id => _asInt(_info['_id']) ?? 0;
  String get genre => (_info['name'] ?? '').toString();
  int get numOfSongs => _asInt(_info['num_of_songs']) ?? 0;
}

/// Lightweight playlist model (for MediaStore playlist compatibility).
class PlaylistModel {
  PlaylistModel(Map<dynamic, dynamic> info)
    : _info = Map<String, dynamic>.from(
        info.map((k, v) => MapEntry(k.toString(), v)),
      );

  final Map<String, dynamic> _info;

  Map<String, dynamic> get getMap => _info;

  int get id => _asInt(_info['_id']) ?? 0;
  String get playlist => (_info['name'] ?? '').toString();
  int get numOfSongs => _asInt(_info['num_of_songs']) ?? 0;
}

/// In-house Android MediaStore query client communicating over
/// `com.sy.meloplay/media_library` (`MediaLibraryPlugin.kt`).
class OnAudioQuery {
  static const MethodChannel _channel = MethodChannel(
    'com.sy.meloplay/media_library',
  );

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
