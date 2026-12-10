import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/app/app.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/app/bootstrap/storage_recovery_gate.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/settings/bloc/locale/locale_cubit.dart';
import 'package:meloplay/src/features/library/bloc/scan/scan_cubit.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/library/bloc/permission/permission_cubit.dart';
import 'package:meloplay/src/features/search/bloc/search_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/library/bloc/favorites/favorites_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/playlists/playlists_cubit.dart';
import 'package:meloplay/src/features/listening_history/bloc/recents/recents_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';

Future<void> bootstrapMeloplay() async {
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

  initStorage(storage: storage, playlistDb: playlistDb);
  sl<StorageMutationCoordinator>().blockMutationsForRecovery();

  // Audio service & player initialize asynchronously inside PlayerBloc (PlayerInit)
  // so the first frame renders immediately without holding the native splash screen.
  runApp(
    StorageRecoveryGate(
      recover: () async {
        await recoverStartupStorage();
        init(storage: storage, playlistDb: playlistDb);
      },
      app: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => sl<LibraryBloc>()),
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
        child: const MyApp(),
      ),
    ),
  );
}
