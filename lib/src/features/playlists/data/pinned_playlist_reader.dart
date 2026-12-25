import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';

abstract interface class PinnedPlaylistReader {
  Future<List<Playlist>> getPinnedPlaylists();
}
