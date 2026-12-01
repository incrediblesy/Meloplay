import 'package:audio_service/audio_service.dart';
import 'package:meloplay/src/core/media/media_library.dart';

extension SongModelToMediaItem on SongModel {
  MediaItem toMediaItem() => MediaItem(
    id: id.toString(),
    title: title,
    artist: artist ?? 'Unknown Artist',
    album: album ?? 'Unknown Album',
    genre: genre ?? 'Unknown Genre',
    duration: Duration(milliseconds: duration ?? 0),
    artUri: Uri.parse('content://media/external/audio/albumart/$albumId'),
    extras: {'uri': uri ?? ''},
  );
}
