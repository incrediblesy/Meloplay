import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';

/// Creates storage-backed lyric resolvers without exposing storage to UI code.
abstract interface class LyricsResolverFactory {
  LyricsResolver create(OnlineLyricsService onlineService);
}
