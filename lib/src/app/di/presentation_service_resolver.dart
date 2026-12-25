import 'package:meloplay/src/app/di/app_lyrics_resolver_factory.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/services/concurrency/exclusive_mutation_runner.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/core/services/preferences/app_storage_preferences.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/features/library/data/library_catalog.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/features/library/data/song_catalog.dart';
import 'package:meloplay/src/features/lyrics/data/lyrics_resolver_factory.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/playlists/data/pinned_playlist_reader.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/shared/media/library/media_library_index.dart';

/// Explicit allowlist of app services that presentation widgets may resolve
/// through [AppScope]. Keeps composition ownership in the app layer.
Object? resolvePresentationService(Type type) {
  if (type == AppStorage) {
    return sl.isRegistered<AppStorage>() ? sl<AppStorage>() : null;
  }
  if (type == AppPreferences) {
    return sl.isRegistered<AppStorage>()
        ? AppStoragePreferences(sl<AppStorage>())
        : null;
  }
  if (type == LibraryCatalog) {
    return sl.isRegistered<LibraryRepository>()
        ? sl<LibraryRepository>()
        : null;
  }
  if (type == SongCatalog) {
    return sl.isRegistered<SongRepository>() ? sl<SongRepository>() : null;
  }
  if (type == PinnedPlaylistReader) {
    return sl.isRegistered<PlaylistDB>() ? sl<PlaylistDB>() : null;
  }
  if (type == LyricsResolverFactory) {
    return sl.isRegistered<AppStorage>()
        ? const AppLyricsResolverFactory()
        : null;
  }
  if (type == BackupService) {
    return sl.isRegistered<BackupService>() ? sl<BackupService>() : null;
  }
  if (type == LibraryRepository) {
    return sl.isRegistered<LibraryRepository>()
        ? sl<LibraryRepository>()
        : null;
  }
  if (type == MediaLibraryIndex) {
    return sl.isRegistered<MediaLibraryIndex>()
        ? sl<MediaLibraryIndex>()
        : null;
  }
  if (type == MusicPlayer) {
    return sl.isRegistered<MusicPlayer>() ? sl<MusicPlayer>() : null;
  }
  if (type == PlaylistDB) {
    return sl.isRegistered<PlaylistDB>() ? sl<PlaylistDB>() : null;
  }
  if (type == SongRepository) {
    return sl.isRegistered<SongRepository>() ? sl<SongRepository>() : null;
  }
  if (type == ExclusiveMutationRunner || type == StorageMutationCoordinator) {
    return sl.isRegistered<StorageMutationCoordinator>()
        ? sl<StorageMutationCoordinator>()
        : null;
  }
  return null;
}
