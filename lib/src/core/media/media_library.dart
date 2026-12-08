import 'package:flutter/services.dart';

/// Sort fields supported by [MediaLibrary.querySongs].
enum SongSortField {
  title,
  artist,
  album,
  duration,
  dateAdded,
  size,
  displayName,
}

/// Sort direction for media queries.
enum SortOrder { ascending, descending }

/// Artwork entity kind for [MediaLibrary.queryArtwork].
enum ArtworkKind { audio, album, artist, genre }

/// Output image format for [MediaLibrary.queryArtwork].
enum ArtworkImageFormat { jpeg, png }

/// Parent collection filter for [MediaLibrary.querySongsFrom].
enum AudioCollectionFilter { albumId, artistId, genreId }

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
      albumArtist = map['album_artist']?.toString(),
      genre = map['genre']?.toString(),
      genreId = _asInt(map['genre_id']),
      composer = map['composer']?.toString(),
      dateAdded = _asInt(map['date_added']),
      dateModified = _asInt(map['date_modified']),
      duration = _asInt(map['duration']),
      title = (map['title'] ?? map['_display_name_wo_ext'] ?? '').toString(),
      track = _asInt(map['track']),
      year = _asInt(map['year']),
      bitrate = _asInt(map['bitrate']),
      discNumber = map['disc_number']?.toString(),
      mimeType = map['mime_type']?.toString(),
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
  final String? albumArtist;
  final String? genre;
  final int? genreId;
  final String? composer;
  final int? dateAdded;
  final int? dateModified;
  final int? duration;
  final String title;
  final int? track;
  final int? year;
  final int? bitrate;
  final String? discNumber;
  final String? mimeType;
  final String fileExtension;
  final bool? isMusic;
  final bool? isAlarm;
  final bool? isNotification;
  final bool? isPodcast;
  final bool? isRingtone;

  /// Rounded audio bitrate in kbps (e.g. `320`), or null if unavailable.
  int? get bitrateKbps =>
      bitrate != null && bitrate! > 0 ? (bitrate! / 1000).round() : null;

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

/// Typed outcome of [MediaLibrary.updateSongTags].
enum TagUpdateStatus {
  embeddedWritten,
  mediaStoreOnly,
  unsupported,
  permissionDenied,
  failed,
}

class TagUpdateResult {
  const TagUpdateResult({required this.status, this.detail});

  final TagUpdateStatus status;
  final String? detail;

  bool get isSuccess =>
      status == TagUpdateStatus.embeddedWritten ||
      status == TagUpdateStatus.mediaStoreOnly;

  static TagUpdateResult fromChannel(Object? raw) {
    if (raw is bool) {
      return TagUpdateResult(
        status: raw ? TagUpdateStatus.embeddedWritten : TagUpdateStatus.failed,
      );
    }
    if (raw is Map) {
      final statusStr = raw['status']?.toString();
      final detail = raw['detail']?.toString();
      final status = switch (statusStr) {
        'embedded_written' => TagUpdateStatus.embeddedWritten,
        'mediastore_only' => TagUpdateStatus.mediaStoreOnly,
        'unsupported' => TagUpdateStatus.unsupported,
        'permission_denied' => TagUpdateStatus.permissionDenied,
        _ => TagUpdateStatus.failed,
      };
      return TagUpdateResult(status: status, detail: detail);
    }
    return const TagUpdateResult(status: TagUpdateStatus.failed);
  }
}

/// In-house Android MediaStore client communicating over
/// `com.sy.meloplay/media_library` and `com.sy.meloplay/media_library_events`.
class MediaLibrary {
  static const MethodChannel _channel = MethodChannel(
    'com.sy.meloplay/media_library',
  );
  static const EventChannel _eventsChannel = EventChannel(
    'com.sy.meloplay/media_library_events',
  );

  Stream<void>? _onLibraryChanged;

  /// Broadcast stream emitting whenever Android's `MediaStore.Audio` changes.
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
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async {
    final raw = await _channel.invokeListMethod<dynamic>('querySongs', {
      'sortType': sortBy.index,
      'orderType': order.index,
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

  Future<List<SongModel>> querySongsFrom(
    AudioCollectionFilter filter,
    int id,
  ) async {
    final raw = await _channel.invokeListMethod<dynamic>('queryAudiosFrom', {
      'type': filter.index,
      'where': id,
    });
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(SongModel.new).toList();
  }

  Future<List<SongModel>> searchSongs(String query) async {
    final raw = await _channel.invokeListMethod<dynamic>('queryWithFilters', {
      'query': query,
      'type': 0,
    });
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(SongModel.new).toList();
  }

  Future<List<AlbumModel>> searchAlbums(String query) async {
    final raw = await _channel.invokeListMethod<dynamic>('queryWithFilters', {
      'query': query,
      'type': 1,
    });
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(AlbumModel.new).toList();
  }

  Future<List<ArtistModel>> searchArtists(String query) async {
    final raw = await _channel.invokeListMethod<dynamic>('queryWithFilters', {
      'query': query,
      'type': 2,
    });
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(ArtistModel.new).toList();
  }

  Future<List<GenreModel>> searchGenres(String query) async {
    final raw = await _channel.invokeListMethod<dynamic>('queryWithFilters', {
      'query': query,
      'type': 3,
    });
    if (raw == null) return const [];
    return raw.whereType<Map<dynamic, dynamic>>().map(GenreModel.new).toList();
  }

  Future<Uint8List?> queryArtwork(
    int id,
    ArtworkKind kind, {
    ArtworkImageFormat format = ArtworkImageFormat.jpeg,
    int size = 256,
    int quality = 90,
  }) async {
    return _channel.invokeMethod<Uint8List>('queryArtwork', {
      'id': id,
      'type': kind.index,
      'format': format.index,
      'size': size,
      'quality': quality,
    });
  }

  /// Deletes a track via Android Scoped Storage (`MediaStore.createDeleteRequest`
  /// on API 30+, `RecoverableSecurityException` on API 29, direct delete on ≤ 28).
  Future<bool> deleteSong(int id, {String? path}) async {
    final deleted = await _channel.invokeMethod<bool>('deleteSong', {
      'id': id,
      'path': path,
    });
    return deleted ?? false;
  }

  /// Updates ID3/MediaStore metadata for a local audio track, requesting Scoped
  /// Storage write access on Android 10+.
  Future<TagUpdateResult> updateSongTags({
    required int id,
    required String title,
    required String artist,
    required String album,
    String albumArtist = '',
    String genre = '',
    String year = '',
    String track = '',
    String disc = '',
    String? path,
    String? mimeType,
  }) async {
    final raw = await _channel.invokeMethod<Object?>('updateSongTags', {
      'id': id,
      'title': title,
      'artist': artist,
      'album': album,
      'albumArtist': albumArtist,
      'genre': genre,
      'year': year,
      'track': track,
      'disc': disc,
      'path': path,
      'mimeType': mimeType,
    });
    return TagUpdateResult.fromChannel(raw);
  }
}
