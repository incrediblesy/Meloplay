import 'dart:async';
import 'dart:io';

import 'package:meloplay/src/shared/media/library/album_grouper.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';

/// Immutable, versioned snapshot of device audio tracks separating raw
/// MediaStore entries from scan-filtered entries with O(1) lookup indices.
class MediaLibrarySnapshot {
  MediaLibrarySnapshot({
    required this.version,
    required this.filterSignature,
    required List<SongModel> rawSongs,
    required List<SongModel> filteredSongs,
  }) : rawSongs = List.unmodifiable(rawSongs),
       filteredSongs = List.unmodifiable(filteredSongs),
       rawById = Map.unmodifiable({for (final s in rawSongs) s.id: s}),
       filteredById = Map.unmodifiable({
         for (final s in filteredSongs) s.id: s,
       }),
       filteredByAlbumId = _groupByInt(filteredSongs, (s) => s.albumId),
       filteredByArtistId = _groupByInt(filteredSongs, (s) => s.artistId),
       filteredByGenreId = _groupByInt(filteredSongs, (s) => s.genreId),
       filteredGenreNamesLower = Set.unmodifiable({
         for (final s in filteredSongs)
           if (s.genre != null && s.genre!.trim().isNotEmpty)
             s.genre!.trim().toLowerCase(),
       }),
       groupedAlbums = AlbumGrouper.group(filteredSongs) {
    groupedAlbumsByKey = Map<String, GroupedAlbum>.unmodifiable({
      for (final g in groupedAlbums) g.groupKey: g,
    });
    final byId = <int, GroupedAlbum>{};
    for (final g in groupedAlbums) {
      for (final aid in g.albumIds) {
        byId.putIfAbsent(aid, () => g);
      }
      byId.putIfAbsent(g.album.id, () => g);
    }
    groupedAlbumsByAlbumId = Map<int, GroupedAlbum>.unmodifiable(byId);
  }

  final int version;
  final String filterSignature;
  final List<SongModel> rawSongs;
  final List<SongModel> filteredSongs;
  final Map<int, SongModel> rawById;
  final Map<int, SongModel> filteredById;
  final Map<int, List<SongModel>> filteredByAlbumId;
  final Map<int, List<SongModel>> filteredByArtistId;
  final Map<int, List<SongModel>> filteredByGenreId;
  final Set<String> filteredGenreNamesLower;
  final List<GroupedAlbum> groupedAlbums;
  late final Map<String, GroupedAlbum> groupedAlbumsByKey;
  late final Map<int, GroupedAlbum> groupedAlbumsByAlbumId;

  static Map<int, List<SongModel>> _groupByInt(
    List<SongModel> songs,
    int? Function(SongModel) keyOf,
  ) {
    final map = <int, List<SongModel>>{};
    for (final song in songs) {
      final key = keyOf(song);
      if (key != null) {
        map.putIfAbsent(key, () => []).add(song);
      }
    }
    return Map.unmodifiable(
      map.map((k, v) => MapEntry(k, List<SongModel>.unmodifiable(v))),
    );
  }
}

/// Centralized, coalescing media-library snapshot & index backed by
/// [MediaLibrary]. Prevents redundant MediaStore scans across Home, Search,
/// and collection views while keeping raw and scan-filtered views separate.
class MediaLibraryIndex {
  MediaLibraryIndex({
    required MediaLibrary mediaLibrary,
    required AppStorage storage,
    bool listenToChanges = true,
  }) : _mediaLibrary = mediaLibrary,
       _storage = storage {
    if (listenToChanges) {
      _changesSub = _mediaLibrary.onLibraryChanged.listen((_) => invalidate());
    }
  }

  final MediaLibrary _mediaLibrary;
  final AppStorage _storage;
  StreamSubscription<void>? _changesSub;

  MediaLibrarySnapshot? _cached;
  Future<MediaLibrarySnapshot>? _inFlight;
  int _version = 0;

  MediaLibrarySnapshot? get currentSnapshot => _cached;

  /// Computes a deterministic signature of active scan filter settings.
  static String computeFilterSignature(AppStorage storage) {
    final minDur = storage.getValue<int>(
      HiveBox.minSongDurationKey,
      defaultValue: 0,
    );
    final minSize = storage.getValue<int>(
      HiveBox.minSongSizeKey,
      defaultValue: 0,
    );
    final excluded =
        storage
            .getValue<List<dynamic>>(
              HiveBox.excludedFoldersKey,
              defaultValue: const <dynamic>[],
            )
            .map((e) => e.toString().replaceAll('\\', '/').toLowerCase())
            .toList()
          ..sort();
    return '$minDur|$minSize|${excluded.join(';')}';
  }

  /// Applies duration, file-size, and excluded-folder scan filters to [songs].
  static List<SongModel> applyFilters(
    List<SongModel> songs,
    AppStorage storage,
  ) {
    final minDurationSec = storage.getValue<int>(
      HiveBox.minSongDurationKey,
      defaultValue: 0,
    );
    final minSizeKb = storage.getValue<int>(
      HiveBox.minSongSizeKey,
      defaultValue: 0,
    );
    final excludedRaw = storage.getValue<List<dynamic>>(
      HiveBox.excludedFoldersKey,
      defaultValue: const <dynamic>[],
    );
    final excludedSet = excludedRaw
        .map((e) => e.toString().replaceAll('\\', '/').toLowerCase())
        .toSet();

    if (minDurationSec <= 0 && minSizeKb <= 0 && excludedSet.isEmpty) {
      return List<SongModel>.from(songs);
    }

    final result = <SongModel>[];
    for (final song in songs) {
      if ((song.duration ?? 0) < minDurationSec * 1000 ||
          song.size < minSizeKb * 1024) {
        continue;
      }
      if (excludedSet.isNotEmpty && song.data.isNotEmpty) {
        final parent = File(song.data).parent.path
            .replaceAll('\\', '/')
            .toLowerCase();
        if (excludedSet.contains(parent)) {
          continue;
        }
      }
      result.add(song);
    }
    return result;
  }

  /// Returns an up-to-date [MediaLibrarySnapshot], coalescing concurrent loads.
  /// If only scan filters changed, rebuilds the filtered index in-memory with
  /// zero additional MediaStore queries.
  Future<MediaLibrarySnapshot> getSnapshot({bool forceRefresh = false}) {
    final sig = computeFilterSignature(_storage);
    final existing = _cached;
    if (!forceRefresh && existing != null) {
      if (existing.filterSignature == sig) {
        return Future.value(existing);
      }
      // Filters changed: re-filter already-loaded rawSongs without re-querying.
      final rebuilt = MediaLibrarySnapshot(
        version: ++_version,
        filterSignature: sig,
        rawSongs: existing.rawSongs,
        filteredSongs: applyFilters(existing.rawSongs, _storage),
      );
      _cached = rebuilt;
      return Future.value(rebuilt);
    }

    if (!forceRefresh && _inFlight != null) {
      return _inFlight!;
    }

    final loadVersion = ++_version;
    late final Future<MediaLibrarySnapshot> future;
    future = () async {
      try {
        final rawSongs = await _mediaLibrary.querySongs();
        final currentSig = computeFilterSignature(_storage);
        final snapshot = MediaLibrarySnapshot(
          version: loadVersion,
          filterSignature: currentSig,
          rawSongs: rawSongs,
          filteredSongs: applyFilters(rawSongs, _storage),
        );
        if (loadVersion == _version) {
          _cached = snapshot;
        }
        return snapshot;
      } finally {
        if (identical(_inFlight, future)) {
          _inFlight = null;
        }
      }
    }();
    _inFlight = future;
    return future;
  }

  /// Marks the cached snapshot stale so the next read refreshes from MediaStore.
  void invalidate() {
    _version++;
    _cached = null;
    _inFlight = null;
  }

  Future<void> dispose() async {
    await _changesSub?.cancel();
    _changesSub = null;
  }
}
