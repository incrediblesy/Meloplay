import 'dart:io';

import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
import 'package:meloplay/src/core/media/media_library.dart';

class HomeRepository {
  HomeRepository({
    required this._audioQuery,
    required this._storage,
  });

  final OnAudioQuery _audioQuery;
  final AppStorage _storage;

  Future<List<SongModel>> getSongs() async {
    final sortTypeIndex = _storage.getValue<int>(
      HiveBox.songSortTypeKey,
      defaultValue: SongSortType.TITLE.index,
    );
    final orderTypeIndex = _storage.getValue<int>(
      HiveBox.songOrderTypeKey,
      defaultValue: OrderType.ASC_OR_SMALLER.index,
    );

    final safeSortType = sortTypeIndex >= 0 && sortTypeIndex < SongSortType.values.length
        ? SongSortType.values[sortTypeIndex]
        : SongSortType.TITLE;
    final safeOrderType = orderTypeIndex >= 0 && orderTypeIndex < OrderType.values.length
        ? OrderType.values[orderTypeIndex]
        : OrderType.ASC_OR_SMALLER;

    final songs = await _audioQuery.querySongs(
      sortType: safeSortType,
      orderType: safeOrderType,
    );

    return _applyFilters(songs);
  }

  /// Queries all device songs without applying scan filters (used by Scan
  /// Settings to discover all folders, including currently excluded ones).
  Future<List<SongModel>> getAllSongsUnfiltered() => _audioQuery.querySongs();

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

    songs.removeWhere((song) {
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

    return songs;
  }

  Future<List<SongModel>> getSongsByAlbum(int albumId) async {
    final songs = await _audioQuery.queryAudiosFrom(
      AudiosFromType.ALBUM_ID,
      albumId,
    );
    return _applyFilters(songs);
  }

  Future<List<SongModel>> getSongsByArtist(int artistId) async {
    final songs = await _audioQuery.queryAudiosFrom(
      AudiosFromType.ARTIST_ID,
      artistId,
    );
    return _applyFilters(songs);
  }

  Future<List<SongModel>> getSongsByGenre(int genreId) async {
    final songs = await _audioQuery.queryAudiosFrom(
      AudiosFromType.GENRE_ID,
      genreId,
    );
    return _applyFilters(songs);
  }

  Future<List<ArtistModel>> getArtists() => _audioQuery.queryArtists();

  Future<List<AlbumModel>> getAlbums() => _audioQuery.queryAlbums();

  Future<List<GenreModel>> getGenres() => _audioQuery.queryGenres();

  Future<List<PlaylistModel>> getPlaylists() => _audioQuery.queryPlaylists();

  int get currentSortType => _storage.getValue<int>(
    HiveBox.songSortTypeKey,
    defaultValue: SongSortType.TITLE.index,
  );

  Future<void> sortSongs(int songSortType, int orderType) async {
    await _storage.setValue(HiveBox.songSortTypeKey, songSortType);
    await _storage.setValue(HiveBox.songOrderTypeKey, orderType);
  }
}
