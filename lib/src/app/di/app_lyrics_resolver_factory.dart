import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver_factory.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';

class AppLyricsResolverFactory implements LyricsResolverFactory {
  const AppLyricsResolverFactory();

  @override
  LyricsResolver create(OnlineLyricsService onlineService) => LyricsResolver(
    storage: sl.isRegistered<AppStorage>() ? sl<AppStorage>() : null,
    onlineService: onlineService,
  );
}
