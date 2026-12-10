import 'dart:io';

import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/media/media_library.dart';

/// Canonical grouped album produced by [AlbumGrouper] and shared across Home,
/// Library, and Search so album artist, compilations, multi-disc albums,
/// distinct editions, and same-title collisions behave identically everywhere.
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
/// - Explicit `albumArtist` tags.
/// - Compilation detection & multi-disc compilation unification (e.g. `Disc 1/`
///   and `Disc 2/` under the same album root folder).
/// - Distinct edition separation (same album title + artist in different root
///   folders or different release years stay separate).
/// - Same-title collision isolation across different artists.
/// - Multi-disc unification & disc/track ordering via [sortAlbumTracks].
class AlbumGrouper {
  const AlbumGrouper._();

  static const String variousArtistsLabel = 'Various Artists';
  static const String unknownAlbumLabel = 'Unknown Album';
  static const String unknownArtistLabel = 'Unknown Artist';

  static final RegExp _discFolderPattern = RegExp(
    r'^(?:disc|disk|cd|d)\s*\d+$',
    caseSensitive: false,
  );

  static String? _cleanTag(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower == '<unknown>' || lower == 'unknown') return null;
    return trimmed;
  }

  /// Normalizes the album root directory by stripping trailing disc subfolder
  /// segments (`Disc 1`, `CD 2`, `D1`, etc.) so multi-disc releases under the
  /// same album root unify while distinct editions in separate folders stay
  /// isolated.
  static String albumRootDirLower(String path) {
    if (path.isEmpty) return '';
    var dir = File(path).parent.path.replaceAll('\\', '/');
    while (dir.length > 1 && dir.endsWith('/')) {
      dir = dir.substring(0, dir.length - 1);
    }
    final lastSlash = dir.lastIndexOf('/');
    if (lastSlash > 0) {
      final leaf = dir.substring(lastSlash + 1).trim();
      if (_discFolderPattern.hasMatch(leaf)) {
        dir = dir.substring(0, lastSlash);
      }
    }
    return dir.toLowerCase();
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

    // Pass 1: group co-located tracks by (normalizedAlbum, albumRootDir or albumId)
    // to detect compilations (including multi-disc compilations under one root)
    // and propagate shared explicit albumArtist within an edition.
    final bucketArtists = <String, Set<String>>{};
    final bucketExplicitAlbumArtist = <String, String>{};

    for (final song in songs) {
      final albumTitle = _cleanTag(song.album) ?? unknownAlbumLabel;
      final normAlbum = albumTitle.toLowerCase();
      final bucket = _editionScope(song, normAlbum);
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

    // Pass 2: assign every track its canonical collision-free groupKey.
    final tracksByKey = <String, List<SongModel>>{};
    final displayTitleByKey = <String, String>{};
    final displayArtistByKey = <String, String>{};
    final isCompByKey = <String, bool>{};

    for (final song in songs) {
      final albumTitle = _cleanTag(song.album) ?? unknownAlbumLabel;
      final normAlbum = albumTitle.toLowerCase();
      final scope = _editionScope(song, normAlbum);

      final explicitAa =
          _cleanTag(song.albumArtist) ?? bucketExplicitAlbumArtist[scope];
      final trackArtist = _cleanTag(song.artist);
      final distinctArtists = bucketArtists[scope] ?? const <String>{};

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

      final yearScope = (song.year != null && song.year! > 0)
          ? '|y:${song.year}'
          : '';
      final key = isCompilation
          ? '$normAlbum|__compilation__|$scope$yearScope'
          : '$normAlbum|${groupingArtist.toLowerCase()}|$scope$yearScope';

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

  /// Computes the edition scope for [song]: prefers normalized album root folder
  /// (which strips `Disc 1`/`CD 2` subfolders so multi-disc editions unify while
  /// separate edition folders stay distinct), falling back to MediaStore
  /// `albumId` when no file path is available.
  static String _editionScope(SongModel song, String normAlbum) {
    final rootDir = albumRootDirLower(song.data);
    if (rootDir.isNotEmpty) {
      return 'root:$rootDir';
    }
    final albumId = song.albumId;
    if (albumId != null && albumId > 0) {
      return 'id:$albumId';
    }
    return 'album:$normAlbum';
  }
}
