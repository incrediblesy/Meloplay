import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';
import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_cover_storage.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
// ignore: depend_on_referenced_packages
import 'package:meta/meta.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

part 'playlists_state.dart';

class PlaylistsCubit extends Cubit<PlaylistsState> {
  PlaylistsCubit({PlaylistDB? dbService})
    : _dbService = dbService ?? PlaylistDB(),
      super(PlaylistsInitial());

  final PlaylistDB _dbService;
  Future<void> _queueTail = Future<void>.value();

  /// Serializes all playlist state operations so slower older mutations or
  /// queries cannot overwrite newer results with stale loading/error states.
  Future<T> _enqueue<T>(Future<T> Function() action) {
    final previous = _queueTail;
    final completer = Completer<T>();
    _queueTail = completer.future.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    previous.whenComplete(() async {
      try {
        completer.complete(await action());
      } catch (error, stack) {
        if (!completer.isCompleted) {
          completer.completeError(error, stack);
        }
      }
    });
    return completer.future;
  }

  void _emitError(String errorKey, Object error, StackTrace stack) {
    unawaited(
      ErrorLogger.instance.recordError(error, stack, context: 'Playlists'),
    );
    if (!isClosed) emit(PlaylistsError(errorKey: errorKey));
  }

  Future<void> _queryPlaylists() async {
    try {
      if (!isClosed) emit(PlaylistsLoading());
      final playlists = await _dbService.getPlaylists();
      if (isClosed) return;
      emit(PlaylistsLoaded(playlists));
    } catch (e, s) {
      if (isClosed) return;
      _emitError('playlistLoadFailed', e, s);
    }
  }

  Future<void> queryPlaylists() => _enqueue(_queryPlaylists);

  Future<void> createPlaylist(String name) => _enqueue(() async {
    try {
      if (!isClosed) emit(PlaylistsLoading());
      await _dbService.createPlaylist(name);
      await _queryPlaylists();
    } catch (e, s) {
      _emitError('playlistCreateFailed', e, s);
    }
  });

  Future<int?> createPlaylistWithSongs(String name, List<SongModel> songs) =>
      _enqueue(() async {
        int? playlistId;
        try {
          if (!isClosed) emit(PlaylistsLoading());
          playlistId = await _dbService.createPlaylist(name);
          await _dbService.addMultipleToPlaylist(playlistId, songs);
          await _queryPlaylists();
          return playlistId;
        } catch (e, s) {
          if (playlistId != null) {
            try {
              await _dbService.deletePlaylist(playlistId);
            } catch (rollbackError, rollbackStack) {
              unawaited(
                ErrorLogger.instance.recordError(
                  rollbackError,
                  rollbackStack,
                  context: 'PlaylistsRollback',
                ),
              );
            }
          }
          _emitError('playlistCreateFailed', e, s);
          return null;
        }
      });

  Future<List<SongModel>> _queryPlaylistSongs(int playlistId) async {
    try {
      if (!isClosed) emit(PlaylistsLoading());

      final songs = await _dbService.getPlaylistSongs(
        playlistId,
        rethrowErrors: true,
      );

      if (!isClosed) emit(PlaylistsSongsLoaded(songs, playlistId: playlistId));
      return songs;
    } catch (e, s) {
      _emitError('playlistSongsLoadFailed', e, s);
      return const [];
    }
  }

  Future<List<SongModel>> queryPlaylistSongs(int playlistId) =>
      _enqueue(() => _queryPlaylistSongs(playlistId));

  Future<bool> addToPlaylist(int playlistId, SongModel song) =>
      _enqueue(() async {
        try {
          if (!isClosed) emit(PlaylistsLoading());
          await _dbService.addToPlaylist(playlistId, song);
          await _queryPlaylistSongs(playlistId);
          if (!isClosed) emit(PlaylistUpdated(playlistId: playlistId));
          return true;
        } catch (e, s) {
          _emitError('playlistUpdateFailed', e, s);
          return false;
        }
      });

  Future<bool> removeFromPlaylist(int playlistId, int songId) =>
      _enqueue(() async {
        try {
          if (!isClosed) emit(PlaylistsLoading());
          await _dbService.removeFromPlaylist(playlistId, songId);
          await _queryPlaylistSongs(playlistId);
          if (!isClosed) emit(PlaylistUpdated(playlistId: playlistId));
          return true;
        } catch (e, s) {
          _emitError('playlistUpdateFailed', e, s);
          return false;
        }
      });

  Future<void> deletePlaylist(int playlistId) => _enqueue(() async {
    try {
      if (!isClosed) emit(PlaylistsLoading());
      await _dbService.deletePlaylist(playlistId);
      await _queryPlaylists();
    } catch (e, s) {
      _emitError('playlistDeleteFailed', e, s);
    }
  });

  Future<bool> renamePlaylist(int playlistId, String newName) =>
      _enqueue(() async {
        try {
          if (!isClosed) emit(PlaylistsLoading());
          await _dbService.renamePlaylist(playlistId, newName);
          await _queryPlaylists();
          if (!isClosed) emit(PlaylistUpdated(playlistId: playlistId));
          return true;
        } catch (e, s) {
          _emitError('playlistUpdateFailed', e, s);
          return false;
        }
      });

  Future<bool> updatePlaylistMetadata(
    int playlistId, {
    String? name,
    String? description,
    String? coverPath,
    bool clearCover = false,
  }) => _enqueue(() async {
    try {
      await _dbService.updatePlaylistMetadata(
        playlistId,
        name: name,
        description: description,
        coverPath: coverPath,
        clearCover: clearCover,
      );
      await _queryPlaylists();
      if (!isClosed) emit(PlaylistUpdated(playlistId: playlistId));
      return true;
    } catch (e, s) {
      _emitError('playlistUpdateFailed', e, s);
      return false;
    }
  });

  Future<bool> setPlaylistPinned(int playlistId, bool pinned) =>
      _enqueue(() async {
        try {
          await _dbService.setPlaylistPinned(playlistId, pinned);
          await _queryPlaylists();
          return true;
        } catch (e, s) {
          _emitError('playlistUpdateFailed', e, s);
          return false;
        }
      });

  Future<void> reorderPinnedPlaylists(List<int> orderedIds) =>
      _enqueue(() async {
        try {
          await _dbService.reorderPinnedPlaylists(orderedIds);
          await _queryPlaylists();
        } catch (e, s) {
          _emitError('playlistUpdateFailed', e, s);
        }
      });

  Future<int?> createSmartPlaylist(
    String name,
    SmartPlaylistDefinition definition, {
    String description = '',
  }) => _enqueue(() async {
    try {
      final id = await _dbService.createSmartPlaylist(
        name,
        definition,
        description: description,
      );
      await _queryPlaylists();
      return id;
    } catch (e, s) {
      _emitError('playlistCreateFailed', e, s);
      return null;
    }
  });

  Future<bool> updateSmartPlaylist(
    int playlistId, {
    String? name,
    String? description,
    required SmartPlaylistDefinition definition,
  }) => _enqueue(() async {
    try {
      await _dbService.updatePlaylistMetadata(
        playlistId,
        name: name,
        description: description,
        smartDefinition: definition,
      );
      await _queryPlaylists();
      if (!isClosed) emit(PlaylistUpdated(playlistId: playlistId));
      return true;
    } catch (e, s) {
      _emitError('playlistUpdateFailed', e, s);
      return false;
    }
  });

  Future<String?> importCoverFile(String sourcePath) =>
      PlaylistCoverStorage.importCoverFile(sourcePath);

  Future<bool> isSongInPlaylist(int playlistId, int songId) async {
    return await _dbService.isSongInPlaylist(playlistId, songId);
  }
}
