import 'package:meloplay/src/features/playlists/data/models/smart_playlist.dart';

class Playlist {
  final int id;
  final String playlist;
  final int numOfSongs;
  final String description;
  final String? coverPath;
  final bool isPinned;
  final int pinOrder;
  final bool isSmart;
  final SmartPlaylistDefinition? smartDefinition;

  const Playlist({
    required this.id,
    required this.playlist,
    required this.numOfSongs,
    this.description = '',
    this.coverPath,
    this.isPinned = false,
    this.pinOrder = 0,
    this.isSmart = false,
    this.smartDefinition,
  });

  Playlist copyWith({
    int? id,
    String? playlist,
    int? numOfSongs,
    String? description,
    String? coverPath,
    bool clearCoverPath = false,
    bool? isPinned,
    int? pinOrder,
    bool? isSmart,
    SmartPlaylistDefinition? smartDefinition,
  }) {
    return Playlist(
      id: id ?? this.id,
      playlist: playlist ?? this.playlist,
      numOfSongs: numOfSongs ?? this.numOfSongs,
      description: description ?? this.description,
      coverPath: clearCoverPath ? null : (coverPath ?? this.coverPath),
      isPinned: isPinned ?? this.isPinned,
      pinOrder: pinOrder ?? this.pinOrder,
      isSmart: isSmart ?? this.isSmart,
      smartDefinition: smartDefinition ?? this.smartDefinition,
    );
  }
}
