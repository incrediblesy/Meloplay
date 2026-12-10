import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/app.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/backup_service.dart';
import 'package:meloplay/src/core/services/error_logger.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/core/services/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/core/services/storage/startup_storage_recovery.dart';
import 'package:meloplay/src/features/config/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/config/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/config/bloc/scan/scan_cubit.dart';
import 'package:meloplay/src/features/config/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/home/bloc/permission/permission_cubit.dart';
import 'package:meloplay/src/features/search/bloc/search_bloc.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/playlists/bloc/recents/recents_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorLogger.instance.installGlobalHandlers();

  // Keep decoded album/artist artwork hot in memory during fast scrolling.
  PaintingBinding.instance.imageCache
    ..maximumSize = 400
    ..maximumSizeBytes = 120 << 20;

  // Initialize Hive storage & playlist DB in parallel
  final playlistDb = PlaylistDB();
  final storageFuture = HiveAppStorage.initAndOpen();
  await playlistDb.init();
  final storage = await storageFuture;

  // Initialize dependency injection
  init(storage: storage, playlistDb: playlistDb);

  // Keep all storage mutations locked until both durable journals recover.
  final recovery = StartupStorageRecovery(sl<BackupService>());
  sl<StorageMutationCoordinator>().blockMutationsForRecovery();
  try {
    await sl<BackupService>().recoverPendingRestore();
  } catch (e, st) {
    recovery.requireRecovery();
    unawaited(
      ErrorLogger.instance.recordError(
        e,
        st,
        context: 'StartupStorageRecovery',
      ),
    );
  }

  // Audio service & player initialize asynchronously inside PlayerBloc (PlayerInit)
  // so the first frame renders immediately without holding the native splash screen.
  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => sl<HomeBloc>()),
        BlocProvider(create: (_) => sl<PermissionCubit>()..checkAndRequest()),
        BlocProvider(create: (_) => sl<ThemeBloc>()),
        BlocProvider(create: (_) => sl<LocaleCubit>()),
        BlocProvider(create: (_) => sl<SongBloc>()),
        BlocProvider(create: (_) => sl<FavoritesBloc>()),
        BlocProvider(create: (_) => sl<PlayerBloc>()..add(PlayerInit())),
        BlocProvider(create: (_) => sl<RecentsBloc>()),
        BlocProvider(create: (_) => sl<SearchBloc>()),
        BlocProvider(create: (_) => sl<ScanCubit>()),
        BlocProvider(create: (_) => sl<PlaylistsCubit>()),
        BlocProvider(create: (_) => sl<EqualizerCubit>()),
      ],
      child: MyApp(storageRecovery: recovery),
    ),
  );
}
