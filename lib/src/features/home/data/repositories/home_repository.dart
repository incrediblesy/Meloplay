import 'dart:io';

import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/hive_box.dart';

class HomeRepository {
  HomeRepository({
    required MediaLibrary audioQuery,
    required AppStorage storage,
  }) : _mediaLibrary = audioQuery,
       _storage = storage;

  final MediaLibrary _mediaLibrary;
  final AppStorage _storage;

  bool get _hasActiveFilters {
    final minDur = _storage.getValue<int>(
      HiveBox.minSongDurationKey,
      defaultValue: 0,
    );
    final minSize = _storage.getValue<int>(
      HiveBox.minSongSizeKey,
      defaultValue: 0,
    );
    final excluded = _storage.getValue<List<dynamic>>(
      HiveBox.excludedFoldersKey,
      defaultValue: const <dynamic>[],
    );
    return minDur > 0 || minSize > 0 || excluded.isNotEmpty;
  }

  Future<List<SongModel>> getSongs() async {
    final sortTypeIndex = _storage.getValue<int>(
      HiveBox.songSortTypeKey,
      defaultValue: SongSortField.title.index,
    );
    final orderTypeIndex = _storage.getValue<int>(
      HiveBox.songOrderTypeKey,
      defaultValue: SortOrder.ascending.index,
    );

    final safeSort =
        sortTypeIndex >= 0 && sortTypeIndex < SongSortField.values.length
        ? SongSortField.values[sortTypeIndex]
        : SongSortField.title;
    final safeOrder =
        orderTypeIndex >= 0 && orderTypeIndex < SortOrder.values.length
        ? SortOrder.values[orderTypeIndex]
        : SortOrder.ascending;

    final songs = await _mediaLibrary.querySongs(
      sortBy: safeSort,
      order: safeOrder,
    );

    return _applyFilters(songs);
  }

  /// Queries all device songs without applying scan filters (used by Scan
  /// Settings to discover all folders, including currently excluded ones).
  Future<List<SongModel>> getAllSongsUnfiltered() => _mediaLibrary.querySongs();

  List<SongModel> _applyFilters(List<SongModel> songs) {
    final minDurationSec = _storage.getValue<int>(
      HiveBox.minSongDurationKey,
      defaultValue: 0,
    );
    final minSizeKb = _storage.getValue<int>(
      HiveBox.minSongSizeKey,
      defaultValue: 0,
    );
    final excludedRaw = _storage.getValue<List<dynamic>>(
      HiveBox.excludedFoldersKey,
      defaultValue: const <dynamic>[],
    );
    final excludedSet = excludedRaw
        .map((e) => e.toString().replaceAll('\\', '/').toLowerCase())
        .toSet();

    final result = List<SongModel>.from(songs);
    result.removeWhere((song) {
      if ((song.duration ?? 0) < minDurationSec * 1000 ||
          song.size < minSizeKb * 1024) {
        return true;
      }
      if (excludedSet.isNotEmpty && song.data.isNotEmpty) {
        final parent = File(song.data).parent.path
            .replaceAll('\\', '/')
            .toLowerCase();
        if (excludedSet.contains(parent)) {
          return true;
        }
      }
      return false;
    });

    return result;
  }

  Future<List<SongModel>> getSongsByAlbum(int albumId) async {
    final songs = await _mediaLibrary.querySongsFrom(
      AudioCollectionFilter.albumId,
      albumId,
    );
    return _applyFilters(songs);
  }

  Future<List<SongModel>> getSongsByArtist(int artistId) async {
    final songs = await _mediaLibrary.querySongsFrom(
      AudioCollectionFilter.artistId,
      artistId,
    );
    return _applyFilters(songs);
  }

  Future<List<SongModel>> getSongsByGenre(int genreId) async {
    final songs = await _mediaLibrary.querySongsFrom(
      AudioCollectionFilter.genreId,
      genreId,
    );
    return _applyFilters(songs);
  }

  Future<List<AlbumModel>> getAlbums() async {
    final albums = await _mediaLibrary.queryAlbums();
    if (!_hasActiveFilters) return albums;
    final filteredSongs = await getSongs();
    final counts = <int, int>{};
    for (final s in filteredSongs) {
      final id = s.albumId;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    return albums
        .where((a) => (counts[a.id] ?? 0) > 0)
        .map(
          (a) => AlbumModel({
            ...a.getMap,
            'numsongs': counts[a.id]!,
          }),
        )
        .toList();
  }

  Future<List<ArtistModel>> getArtists() async {
    final artists = await _mediaLibrary.queryArtists();
    if (!_hasActiveFilters) return artists;
    final filteredSongs = await getSongs();
    final counts = <int, int>{};
    for (final s in filteredSongs) {
      final id = s.artistId;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    return artists
        .where((a) => (counts[a.id] ?? 0) > 0)
        .map(
          (a) => ArtistModel({
            ...a.getMap,
            'number_of_tracks': counts[a.id]!,
          }),
        )
        .toList();
  }

  Future<List<GenreModel>> getGenres() async {
    final genres = await _mediaLibrary.queryGenres();
    if (!_hasActiveFilters) return genres;
    final filteredSongs = await getSongs();
    final counts = <int, int>{};
    for (final s in filteredSongs) {
      final id = s.genreId;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    if (counts.isEmpty) return genres;
    return genres
        .where((g) => (counts[g.id] ?? 0) > 0)
        .map(
          (g) => GenreModel({
            ...g.getMap,
            'num_of_songs': counts[g.id]!,
          }),
        )
        .toList();
  }

  int get currentSortType => _storage.getValue<int>(
    HiveBox.songSortTypeKey,
    defaultValue: SongSortField.title.index,
  );

  Future<void> sortSongs(int sortField, int sortOrder) async {
    await _storage.setValue(HiveBox.songSortTypeKey, sortField);
    await _storage.setValue(HiveBox.songOrderTypeKey, sortOrder);
  }
}
