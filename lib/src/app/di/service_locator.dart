import 'package:get_it/get_it.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_spool.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/settings/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/library/bloc/scan/scan_cubit.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/bloc/permission/permission_cubit.dart';
import 'package:meloplay/src/features/search/bloc/search_bloc.dart';
import 'package:meloplay/src/features/library/data/repositories/library_repository.dart';
import 'package:meloplay/src/features/search/data/repositories/search_repository.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/library/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/listening_history/bloc/recents/recents_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_memory_cache.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/library/media_library_index.dart';

final sl = GetIt.instance;

void initStorage({
  required AppStorage storage,
  required PlaylistDB playlistDb,
  PlaybackActivitySpool? activitySpool,
}) {
  ArtworkMemoryCache.defaultMediaLibrary = () => sl<MediaLibrary>();
  if (sl.isRegistered<AppStorage>()) return;

  /// -----------------------
  /// STORAGE & SERVICES
  /// -----------------------

  sl.registerSingleton<AppStorage>(storage);
  final coordinator = StorageMutationCoordinator();
  if (storage is HiveAppStorage) storage.attachCoordinator(coordinator);
  sl.registerSingleton<StorageMutationCoordinator>(coordinator);
  playlistDb.attachCoordinator(coordinator);
  sl.registerSingleton<PlaylistDB>(playlistDb);
  final directory = storage is HiveAppStorage ? storage.directory : null;
  if (activitySpool != null) {
    sl.registerSingleton(activitySpool);
  } else if (directory != null) {
    sl.registerSingleton(
      PlaybackActivitySpool(directory: () async => directory),
    );
  }
  sl.registerLazySingleton<BackupService>(
    () => BackupService(
      storage: sl(),
      playlistDb: sl(),
      coordinator: sl(),
      onDataChanged: () {
        if (sl.isRegistered<SongRepository>()) {
          sl<SongRepository>().notifyExternalDataChanged();
        }
      },
    ),
  );
}

Future<void> recoverStartupStorage() async {
  await sl<BackupService>().recoverPendingRestore();
  if (!sl.isRegistered<PlaybackActivitySpool>()) return;
  final coordinator = sl<StorageMutationCoordinator>();
  final spool = sl<PlaybackActivitySpool>();
  SongRepository? recoveryRepository;
  try {
    await spool.replay(({
      required activityId,
      required songId,
      required addedSeconds,
      required addedPlays,
      required now,
    }) {
      final repository = recoveryRepository ??= SongRepository(
        storage: sl(),
        audioQuery: MediaLibrary(),
        playlistDb: sl(),
        coordinator: coordinator,
        protectedActivityIds: spool.protectedIds,
      );
      return repository.recordQualifiedPlayAndActivity(
        activityId: activityId,
        songId: songId,
        addedSeconds: addedSeconds,
        addedPlays: addedPlays,
        now: now,
      );
    });
  } catch (_) {
    coordinator.blockMutationsForRecovery();
    rethrow;
  }
}

void init({required AppStorage storage, required PlaylistDB playlistDb}) {
  initStorage(storage: storage, playlistDb: playlistDb);
  if (sl.isRegistered<SongRepository>()) return;
  if (sl<StorageMutationCoordinator>().isRecoveryBlocked) {
    throw StateError('Application services require recovered storage.');
  }
  final activitySpool = sl.isRegistered<PlaybackActivitySpool>()
      ? sl<PlaybackActivitySpool>()
      : null;

  /// -----------------------
  /// THIRD PARTY
  /// -----------------------

  sl.registerLazySingleton<AndroidEqualizer>(() => AndroidEqualizer());

  // Single AudioPlayer instance (VERY IMPORTANT)
  sl.registerLazySingleton<AudioPlayer>(
    () => AudioPlayer(
      audioPipeline: AudioPipeline(
        androidAudioEffects: [sl<AndroidEqualizer>()],
      ),
    ),
  );

  sl.registerLazySingleton<MediaLibrary>(() => MediaLibrary());
  sl.registerLazySingleton<MediaLibraryIndex>(
    () => MediaLibraryIndex(mediaLibrary: sl(), storage: sl()),
  );

  /// -----------------------
  /// REPOSITORIES
  /// -----------------------

  sl.registerLazySingleton(
    () => LibraryRepository(
      audioQuery: sl(),
      storage: sl(),
      libraryIndex: sl(),
      coordinator: sl(),
    ),
  );
  sl.registerLazySingleton(
    () => SongRepository(
      storage: sl(),
      audioQuery: sl(),
      playlistDb: sl(),
      coordinator: sl(),
      protectedActivityIds: activitySpool?.protectedIds,
    ),
  );
  sl.registerLazySingleton(
    () => SearchRepository(audioQuery: sl(), storage: sl(), libraryIndex: sl()),
  );

  // MusicPlayer abstraction using SAME AudioPlayer
  sl.registerLazySingleton<MusicPlayer>(
    () => JustAudioPlayer(
      storage: sl(),
      songRepository: sl(),
      player: sl(),
      equalizer: sl(),
      activitySpool: activitySpool,
    ),
  );

  /// -----------------------
  /// BLOCS
  /// -----------------------

  sl.registerFactory(() => ThemeBloc(storage: sl()));

  sl.registerFactory(() => LibraryBloc(repository: sl()));

  sl.registerFactory(() => PlayerBloc(sl()));

  sl.registerFactory(() => SongBloc(repository: sl()));

  sl.registerFactory(() => FavoritesBloc(repository: sl()));

  sl.registerFactory(() => RecentsBloc(repository: sl()));

  sl.registerFactory(() => SearchBloc(repository: sl()));

  /// -----------------------
  /// CUBITS
  /// -----------------------

  sl.registerFactory(() => ScanCubit(storage: sl()));
  sl.registerFactory(() => LocaleCubit(storage: sl()));
  sl.registerFactory(() => PermissionCubit(audioQuery: sl()));
  sl.registerFactory(() => PlaylistsCubit(dbService: sl()));
  sl.registerFactory(() => EqualizerCubit(musicPlayer: sl(), storage: sl()));
}
