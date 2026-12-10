import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Converts neutral library records into just_audio sources and notification
/// metadata. Playback orchestration and queue ownership remain in the player.
class AudioSourceMapper {
  const AudioSourceMapper._();

  static AudioSource? sourceFor(SongModel song) {
    final rawUri = song.uri;
    if (rawUri == null || rawUri.isEmpty) return null;
    final parsedUri = Uri.tryParse(rawUri);
    if (parsedUri == null) return null;
    return AudioSource.uri(parsedUri, tag: mediaItemFor(song));
  }

  static MediaItem mediaItemFor(SongModel song) => MediaItem(
    id: song.id.toString(),
    album: song.album,
    title: song.title,
    artist: song.artist,
    artUri: (Platform.isAndroid && song.albumId != null && song.albumId! > 0)
        ? Uri.parse('content://media/external/audio/albumart/${song.albumId}')
        : null,
    duration: Duration(milliseconds: song.duration ?? 0),
  );
}
