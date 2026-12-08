import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
// ignore: depend_on_referenced_packages
import 'package:meta/meta.dart';
import 'package:meloplay/src/core/media/media_library.dart';

part 'playlists_state.dart';

class PlaylistsCubit extends Cubit<PlaylistsState> {
  PlaylistsCubit({PlaylistDB? dbService})
    : _dbService = dbService ?? PlaylistDB(),
      super(PlaylistsInitial());

  final PlaylistDB _dbService;

  Future<void> queryPlaylists() async {
    try {
      emit(PlaylistsLoading());
      final playlists = await _dbService.getPlaylists();
      emit(PlaylistsLoaded(playlists));
    } catch (e) {
      emit(
        PlaylistsError(message: 'Failed to load playlists: ${e.toString()}'),
      );
    }
  }

  Future<void> createPlaylist(String name) async {
    try {
      emit(PlaylistsLoading());
      await _dbService.createPlaylist(name);
      await queryPlaylists();
    } catch (e) {
      emit(
        PlaylistsError(message: 'Failed to create playlist: ${e.toString()}'),
      );
    }
  }

  Future<int?> createPlaylistWithSongs(
    String name,
    List<SongModel> songs,
  ) async {
    try {
      emit(PlaylistsLoading());
      final playlistId = await _dbService.createPlaylist(name);
      for (final song in songs) {
        await _dbService.addToPlaylist(playlistId, song);
      }
      await queryPlaylists();
      return playlistId;
    } catch (e) {
      emit(
        PlaylistsError(message: 'Failed to create playlist: ${e.toString()}'),
      );
      return null;
    }
  }

  Future<List<SongModel>> queryPlaylistSongs(int playlistId) async {
    try {
      emit(PlaylistsLoading());

      // Get songs from local database
      final songs = await _dbService.getPlaylistSongs(playlistId);

      emit(PlaylistsSongsLoaded(songs, playlistId: playlistId));
      return songs;
    } catch (e) {
      emit(
        PlaylistsError(
          message: 'Failed to load playlist songs: ${e.toString()}',
        ),
      );
      return const [];
    }
  }

  // Update addToPlaylist and removeFromPlaylist in PlaylistsCubit
  Future<bool> addToPlaylist(int playlistId, SongModel song) async {
    try {
      emit(PlaylistsLoading());
      await _dbService.addToPlaylist(playlistId, song);
      await queryPlaylistSongs(playlistId);
      emit(PlaylistUpdated(playlistId: playlistId)); // Emit this
      return true;
    } catch (e) {
      emit(
        PlaylistsError(
          message: 'Failed to add song to playlist: ${e.toString()}',
        ),
      );
      return false;
    }
  }

  Future<bool> removeFromPlaylist(int playlistId, int songId) async {
    try {
      emit(PlaylistsLoading());
      await _dbService.removeFromPlaylist(playlistId, songId);
      await queryPlaylistSongs(playlistId);
      emit(PlaylistUpdated(playlistId: playlistId));
      return true;
    } catch (e) {
      emit(
        PlaylistsError(
          message: 'Failed to remove song from playlist: ${e.toString()}',
        ),
      );
      return false;
    }
  }

  Future<void> deletePlaylist(int playlistId) async {
    try {
      emit(PlaylistsLoading());
      await _dbService.deletePlaylist(playlistId);
      await queryPlaylists();
    } catch (e) {
      emit(
        PlaylistsError(message: 'Failed to delete playlist: ${e.toString()}'),
      );
    }
  }

  Future<bool> renamePlaylist(int playlistId, String newName) async {
    try {
      emit(PlaylistsLoading());
      await _dbService.renamePlaylist(playlistId, newName);
      emit(PlaylistUpdated(playlistId: playlistId));
      return true;
    } catch (e) {
      emit(
        PlaylistsError(message: 'Failed to rename playlist: ${e.toString()}'),
      );
      return false;
    }
  }

  Future<bool> isSongInPlaylist(int playlistId, int songId) async {
    return await _dbService.isSongInPlaylist(playlistId, songId);
  }
}
