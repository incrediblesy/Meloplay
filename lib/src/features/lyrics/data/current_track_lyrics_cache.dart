import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// One resolved track and one in-flight request, owned by the player route.
class CurrentTrackLyricsCache {
  ({
    int id,
    String path,
    int? modified,
    String title,
    String? artist,
    String? album,
    OnlineLyricsPolicy policy,
  })?
  _key;
  LyricsResolution? _resolution;
  Future<LyricsResolution>? _inFlight;
  int _generation = 0;

  void clear() {
    _generation++;
    _key = null;
    _resolution = null;
    _inFlight = null;
  }

  void _select(SongModel song, LyricsResolver resolver) {
    final key = (
      id: song.id,
      path: song.data,
      modified: song.dateModified,
      title: song.title,
      artist: song.artist,
      album: song.album,
      policy: resolver.getPolicy(),
    );
    if (_key == key) return;
    clear();
    _key = key;
  }

  LyricsResolution? peek(SongModel song, LyricsResolver resolver) {
    _select(song, resolver);
    return _resolution;
  }

  Future<LyricsResolution> resolve(SongModel song, LyricsResolver resolver) {
    final cached = peek(song, resolver);
    if (cached != null) return Future.value(cached);
    return _inFlight ??= _resolve(song, resolver, _generation);
  }

  Future<LyricsResolution> _resolve(
    SongModel song,
    LyricsResolver resolver,
    int generation,
  ) async {
    try {
      final result = await resolver.resolve(song);
      if (generation == _generation &&
          (result.hasLyrics || result.isInstrumental)) {
        _resolution = result;
      }
      return result;
    } finally {
      if (generation == _generation) _inFlight = null;
    }
  }

  void store(SongModel song, LyricsResolver resolver, LyricsResolution result) {
    clear();
    _select(song, resolver);
    if (result.hasLyrics || result.isInstrumental) _resolution = result;
  }
}
