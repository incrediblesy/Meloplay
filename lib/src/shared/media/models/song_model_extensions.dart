import 'package:audio_service/audio_service.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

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

  /// Parsed disc number from `disc_number` tag (e.g. `"2/3"` -> `2`) or
  /// Android MediaStore's `TRACK` encoding (`disc * 1000 + track`), or `null`
  /// when no disc number is present.
  int? get explicitDiscNumber {
    final rawDisc = discNumber?.trim();
    if (rawDisc != null && rawDisc.isNotEmpty) {
      final leading = rawDisc.split('/').first.trim();
      final parsed = int.tryParse(leading);
      if (parsed != null && parsed > 0) return parsed;
    }
    final rawTrack = track ?? 0;
    if (rawTrack >= 1000) {
      final fromTrack = rawTrack ~/ 1000;
      if (fromTrack > 0) return fromTrack;
    }
    return null;
  }

  /// Normalized disc number defaulting to `1` when untagged so mixed-tag
  /// albums sort untagged tracks alongside Disc 1 instead of before Disc 1.
  int get resolvedDiscNumber => explicitDiscNumber ?? 1;

  /// Track number within its disc (`0` when missing).
  int get resolvedTrackNumber {
    final raw = track ?? 0;
    return raw > 0 ? raw % 1000 : 0;
  }
}

/// Sorts album tracks by normalized disc number ascending, then track number
/// ascending (tagged tracks before untagged), then title A–Z.
List<SongModel> sortAlbumTracks(List<SongModel> songs) {
  final sorted = List<SongModel>.from(songs);
  sorted.sort((a, b) {
    final discCompare = a.resolvedDiscNumber.compareTo(b.resolvedDiscNumber);
    if (discCompare != 0) return discCompare;

    final ta = a.resolvedTrackNumber;
    final tb = b.resolvedTrackNumber;
    if (ta > 0 && tb > 0 && ta != tb) return ta.compareTo(tb);
    if (ta > 0 && tb <= 0) return -1;
    if (tb > 0 && ta <= 0) return 1;

    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });
  return sorted;
}
