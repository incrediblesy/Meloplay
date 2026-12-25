import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/shared/media/library/album_grouper.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/library/media_library_index.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/library/data/library_filter_policy.dart';
import 'package:meloplay/src/features/library/data/library_catalog.dart';

class LibraryRepository implements LibraryCatalog {
  LibraryRepository({
    required MediaLibrary audioQuery,
    required AppStorage storage,
    MediaLibraryIndex? libraryIndex,
    StorageMutationCoordinator? coordinator,
  }) : _mediaLibrary = audioQuery,
       _storage = storage,
       _libraryIndex = libraryIndex,
       _coordinator = coordinator;

  final MediaLibrary _mediaLibrary;
  final AppStorage _storage;
  final MediaLibraryIndex? _libraryIndex;
  final StorageMutationCoordinator? _coordinator;

  bool get _hasActiveFilters => LibraryFilterPolicy.hasActiveFilters(_storage);

  @override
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
  @override
  Future<List<SongModel>> getAllSongsUnfiltered() => _mediaLibrary.querySongs();

  List<SongModel> _applyFilters(List<SongModel> songs) =>
      LibraryFilterPolicy.apply(songs, _storage);

  @override
  Future<List<SongModel>> getSongsByAlbum(
    int albumId, {
    String? groupKey,
    String? albumName,
  }) async {
    final index = _libraryIndex;
    if (index != null) {
      final snapshot = await index.getSnapshot();
      if (groupKey != null && groupKey.isNotEmpty) {
        final byKey = snapshot.groupedAlbumsByKey[groupKey];
        if (byKey != null && byKey.songs.isNotEmpty) {
          return List<SongModel>.from(byKey.songs);
        }
      }
      if (albumId != 0) {
        final byId = snapshot.groupedAlbumsByAlbumId[albumId];
        if (byId != null && byId.songs.isNotEmpty) {
          return List<SongModel>.from(byId.songs);
        }
      }
      final normAlbum = albumName?.trim().toLowerCase() ?? '';
      if (normAlbum.isNotEmpty) {
        for (final g in snapshot.groupedAlbums) {
          if (g.album.album.trim().toLowerCase() == normAlbum &&
              g.songs.isNotEmpty) {
            return List<SongModel>.from(g.songs);
          }
        }
        final matched = snapshot.filteredSongs
            .where((s) => (s.album ?? '').trim().toLowerCase() == normAlbum)
            .toList();
        if (matched.isNotEmpty) return sortAlbumTracks(matched);
      }
    }
    if (albumId != 0) {
      final songs = await _mediaLibrary.querySongsFrom(
        AudioCollectionFilter.albumId,
        albumId,
      );
      final filtered = _applyFilters(songs);
      if (filtered.isNotEmpty) return sortAlbumTracks(filtered);
    }
    final normAlbum = albumName?.trim().toLowerCase() ?? '';
    if (normAlbum.isNotEmpty) {
      final allSongs = await getSongs();
      final matched = allSongs
          .where((s) => (s.album ?? '').trim().toLowerCase() == normAlbum)
          .toList();
      if (matched.isNotEmpty) return sortAlbumTracks(matched);
    }
    return const [];
  }

  @override
  Future<List<SongModel>> getSongsByArtist(
    int artistId, {
    String? artistName,
  }) async {
    final normArtist = artistName?.trim().toLowerCase() ?? '';
    final index = _libraryIndex;
    if (index != null) {
      final snapshot = await index.getSnapshot();
      if (artistId != 0) {
        final byId = snapshot.filteredSongs
            .where((s) => s.artistId == artistId)
            .toList();
        if (byId.isNotEmpty) return byId;
      }
      if (normArtist.isNotEmpty) {
        final byName = snapshot.filteredSongs.where((s) {
          final a = (s.artist ?? '').trim().toLowerCase();
          final aa = (s.albumArtist ?? '').trim().toLowerCase();
          return a == normArtist || aa == normArtist;
        }).toList();
        if (byName.isNotEmpty) return byName;
      }
    }
    if (artistId != 0) {
      final songs = await _mediaLibrary.querySongsFrom(
        AudioCollectionFilter.artistId,
        artistId,
      );
      final filtered = _applyFilters(songs);
      if (filtered.isNotEmpty) return filtered;
    }
    if (normArtist.isNotEmpty) {
      final allSongs = await getSongs();
      return allSongs.where((s) {
        final a = (s.artist ?? '').trim().toLowerCase();
        final aa = (s.albumArtist ?? '').trim().toLowerCase();
        return a == normArtist || aa == normArtist;
      }).toList();
    }
    return const [];
  }

  @override
  Future<List<SongModel>> getSongsByGenre(int genreId) async {
    final songs = await _mediaLibrary.querySongsFrom(
      AudioCollectionFilter.genreId,
      genreId,
    );
    return _applyFilters(songs);
  }

  Future<List<SongModel>> _filteredSongsForCollections() async {
    final index = _libraryIndex;
    if (index != null) {
      return (await index.getSnapshot()).filteredSongs;
    }
    return getSongs();
  }

  Future<List<AlbumModel>> getAlbums() async {
    final index = _libraryIndex;
    if (index != null) {
      final snapshot = await index.getSnapshot();
      if (snapshot.groupedAlbums.isNotEmpty) {
        return snapshot.groupedAlbums.map((g) => g.album).toList();
      }
      if (snapshot.rawSongs.isNotEmpty) {
        return const [];
      }
    }
    if (_hasActiveFilters) {
      final filteredSongs = await _filteredSongsForCollections();
      if (filteredSongs.isNotEmpty) {
        return AlbumGrouper.group(filteredSongs).map((g) => g.album).toList();
      }
      if (_libraryIndex != null) return const [];
      return const [];
    }
    final filteredSongs = await _filteredSongsForCollections();
    if (filteredSongs.isNotEmpty) {
      return AlbumGrouper.group(filteredSongs).map((g) => g.album).toList();
    }
    return _mediaLibrary.queryAlbums();
  }

  Future<List<ArtistModel>> getArtists() async {
    final artists = await _mediaLibrary.queryArtists();
    if (!_hasActiveFilters) return artists;
    final filteredSongs = await _filteredSongsForCollections();
    final counts = <int, int>{};
    final albumsByArtist = <int, Set<int>>{};
    for (final s in filteredSongs) {
      final id = s.artistId;
      if (id != null) {
        counts[id] = (counts[id] ?? 0) + 1;
        final albumId = s.albumId;
        if (albumId != null) {
          albumsByArtist.putIfAbsent(id, () => <int>{}).add(albumId);
        }
      }
    }
    return artists
        .where((a) => (counts[a.id] ?? 0) > 0)
        .map(
          (a) => ArtistModel({
            ...a.getMap,
            'number_of_tracks': counts[a.id]!,
            'number_of_albums': albumsByArtist[a.id]?.length ?? 0,
          }),
        )
        .toList();
  }

  Future<List<GenreModel>> getGenres() async {
    final genres = await _mediaLibrary.queryGenres();
    if (!_hasActiveFilters) return genres;
    final filteredSongs = await _filteredSongsForCollections();
    if (filteredSongs.isEmpty) return const [];
    final countsById = <int, int>{};
    final countsByName = <String, int>{};
    for (final s in filteredSongs) {
      final id = s.genreId;
      if (id != null) {
        countsById[id] = (countsById[id] ?? 0) + 1;
      }
      final name = s.genre?.trim().toLowerCase();
      if (name != null && name.isNotEmpty) {
        countsByName[name] = (countsByName[name] ?? 0) + 1;
      }
    }
    if (countsById.isNotEmpty) {
      return genres
          .where((g) => (countsById[g.id] ?? 0) > 0)
          .map(
            (g) => GenreModel({...g.getMap, 'num_of_songs': countsById[g.id]!}),
          )
          .toList();
    }
    if (countsByName.isNotEmpty) {
      return genres
          .where((g) => (countsByName[g.genre.trim().toLowerCase()] ?? 0) > 0)
          .map(
            (g) => GenreModel({
              ...g.getMap,
              'num_of_songs': countsByName[g.genre.trim().toLowerCase()]!,
            }),
          )
          .toList();
    }
    return const [];
  }

  int get currentOrderType => _storage.getValue<int>(
    HiveBox.songOrderTypeKey,
    defaultValue: SortOrder.ascending.index,
  );

  int get currentSortType => _storage.getValue<int>(
    HiveBox.songSortTypeKey,
    defaultValue: SongSortField.title.index,
  );

  Future<void> sortSongs(int sortField, int sortOrder) async {
    if (sortField < 0 || sortField >= SongSortField.values.length) {
      throw ArgumentError.value(sortField, 'sortField');
    }
    if (sortOrder < 0 || sortOrder >= SortOrder.values.length) {
      throw ArgumentError.value(sortOrder, 'sortOrder');
    }
    Future<void> write() async {
      await _storage.setValue(HiveBox.songSortTypeKey, sortField);
      await _storage.setValue(HiveBox.songOrderTypeKey, sortOrder);
    }

    final coordinator = _coordinator;
    if (coordinator == null) {
      await write();
    } else {
      await coordinator.runExclusive(write);
    }
  }
}
