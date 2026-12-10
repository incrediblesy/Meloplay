import 'package:flutter/services.dart';
import 'package:meloplay/src/shared/media/models/media_models.dart';

export 'package:meloplay/src/shared/media/models/media_models.dart';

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
