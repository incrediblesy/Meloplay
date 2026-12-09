import 'dart:io';

import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/media/media_library.dart';

/// Canonical grouped album produced by [AlbumGrouper] and shared across Home,
/// Library, and Search so album artist, compilations, multi-disc albums, and
/// same-title collisions behave identically everywhere.
class GroupedAlbum {
  const GroupedAlbum({
    required this.groupKey,
    required this.album,
    required this.songs,
    required this.isCompilation,
    required this.albumIds,
  });

  final String groupKey;
  final AlbumModel album;
  final List<SongModel> songs;
  final bool isCompilation;
  final Set<int> albumIds;
}

/// Pure-Dart album grouping engine supporting:
/// - Explicit `albumArtist` tags (keeps multi-artist tracks on the same album
///   together under their album artist).
/// - Compilation detection (tracks sharing a folder/MediaStore albumId with
///   multiple distinct artists and no shared albumArtist group under
///   `Various Artists`).
/// - Collision isolation (same album title from different artists/folders never
///   merge together).
/// - Multi-disc unification & disc/track ordering via [sortAlbumTracks].
class AlbumGrouper {
  const AlbumGrouper._();

  static const String variousArtistsLabel = 'Various Artists';
  static const String unknownAlbumLabel = 'Unknown Album';
  static const String unknownArtistLabel = 'Unknown Artist';

  static String? _cleanTag(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower == '<unknown>' || lower == 'unknown') return null;
    return trimmed;
  }

  static String _parentDirLower(String path) {
    if (path.isEmpty) return '';
    return File(path).parent.path.replaceAll('\\', '/').toLowerCase();
  }

  static bool _isCompilationMarker(String? albumArtist) {
    if (albumArtist == null) return false;
    final lower = albumArtist.trim().toLowerCase();
    return lower == 'various artists' ||
        lower == 'various' ||
        lower == 'va' ||
        lower == 'compilation' ||
        lower == 'soundtrack';
  }

  /// Computes a canonical [GroupedAlbum] list from [songs], sorted by album
  /// name ascending with every album's tracklist ordered by disc & track.
  static List<GroupedAlbum> group(List<SongModel> songs) {
    if (songs.isEmpty) return const [];

    // Pass 1: detect compilation buckets for tracks lacking an explicit
    // albumArtist by inspecting (normalizedAlbum, albumId/folder) buckets.
    final bucketArtists = <String, Set<String>>{};
    final bucketExplicitAlbumArtist = <String, String>{};

    for (final song in songs) {
      final albumTitle = _cleanTag(song.album) ?? unknownAlbumLabel;
      final normAlbum = albumTitle.toLowerCase();
      final bucket = _coLocationBucket(song, normAlbum);
      final explicitAa = _cleanTag(song.albumArtist);
      if (explicitAa != null) {
        bucketExplicitAlbumArtist.putIfAbsent(bucket, () => explicitAa);
      }
      final trackArtist = _cleanTag(song.artist);
      if (trackArtist != null) {
        bucketArtists
            .putIfAbsent(bucket, () => <String>{})
            .add(trackArtist.toLowerCase());
      }
    }

    // Pass 2: assign every track its canonical groupKey.
    final tracksByKey = <String, List<SongModel>>{};
    final displayTitleByKey = <String, String>{};
    final displayArtistByKey = <String, String>{};
    final isCompByKey = <String, bool>{};

    for (final song in songs) {
      final albumTitle = _cleanTag(song.album) ?? unknownAlbumLabel;
      final normAlbum = albumTitle.toLowerCase();
      final bucket = _coLocationBucket(song, normAlbum);

      final explicitAa =
          _cleanTag(song.albumArtist) ?? bucketExplicitAlbumArtist[bucket];
      final trackArtist = _cleanTag(song.artist);
      final distinctArtists = bucketArtists[bucket] ?? const <String>{};

      final bool isCompilation;
      final String groupingArtist;
      if (explicitAa != null) {
        isCompilation = _isCompilationMarker(explicitAa);
        groupingArtist = isCompilation ? variousArtistsLabel : explicitAa;
      } else if (distinctArtists.length > 1) {
        isCompilation = true;
        groupingArtist = variousArtistsLabel;
      } else {
        isCompilation = false;
        groupingArtist = trackArtist ?? unknownArtistLabel;
      }

      final key = isCompilation
          ? '$normAlbum|__compilation__|${_compilationScope(song)}'
          : '$normAlbum|${groupingArtist.toLowerCase()}';

      tracksByKey.putIfAbsent(key, () => <SongModel>[]).add(song);
      displayTitleByKey.putIfAbsent(key, () => albumTitle);
      displayArtistByKey.putIfAbsent(key, () => groupingArtist);
      isCompByKey[key] = (isCompByKey[key] ?? false) || isCompilation;
    }

    // Pass 3: build sorted GroupedAlbum records.
    final result = <GroupedAlbum>[];
    for (final entry in tracksByKey.entries) {
      final key = entry.key;
      final sortedSongs = sortAlbumTracks(entry.value);
      final rep = sortedSongs.first;
      final albumIds = <int>{
        for (final s in sortedSongs)
          if (s.albumId != null && s.albumId! > 0) s.albumId!,
      };
      final primaryAlbumId = albumIds.isNotEmpty ? albumIds.first : rep.id;
      final title = displayTitleByKey[key] ?? unknownAlbumLabel;
      final artist = displayArtistByKey[key] ?? unknownArtistLabel;
      final isComp = isCompByKey[key] ?? false;

      final albumModel = AlbumModel(<String, dynamic>{
        '_id': primaryAlbumId,
        'album': title,
        'artist': artist,
        'artist_id': rep.artistId,
        'numsongs': sortedSongs.length,
        'group_key': key,
        'is_compilation': isComp,
      });

      result.add(
        GroupedAlbum(
          groupKey: key,
          album: albumModel,
          songs: List<SongModel>.unmodifiable(sortedSongs),
          isCompilation: isComp,
          albumIds: Set<int>.unmodifiable(albumIds),
        ),
      );
    }

    result.sort(
      (a, b) =>
          a.album.album.toLowerCase().compareTo(b.album.album.toLowerCase()),
    );
    return List<GroupedAlbum>.unmodifiable(result);
  }

  static String _coLocationBucket(SongModel song, String normAlbum) {
    final albumId = song.albumId;
    if (albumId != null && albumId > 0) {
      return 'id:$albumId|$normAlbum';
    }
    final dir = _parentDirLower(song.data);
    return 'dir:$dir|$normAlbum';
  }

  static String _compilationScope(SongModel song) {
    final albumId = song.albumId;
    if (albumId != null && albumId > 0) return 'id:$albumId';
    return 'dir:${_parentDirLower(song.data)}';
  }
}
