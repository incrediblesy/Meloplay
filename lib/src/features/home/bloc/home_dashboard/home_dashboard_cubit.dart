import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/core/services/preferences/app_storage_preferences.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/home/bloc/home_dashboard/home_dashboard_state.dart';
import 'package:meloplay/src/shared/presentation/config/home_sections_config.dart';
import 'package:meloplay/src/features/library/data/song_catalog.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/features/playlists/data/pinned_playlist_reader.dart';

class HomeDashboardCubit extends Cubit<HomeDashboardState> {
  HomeDashboardCubit({
    SongCatalog? songRepository,
    PinnedPlaylistReader? playlistDB,
    AppStorage? storage,
    AppPreferences? preferences,
  }) : _songRepository = songRepository,
       _playlistDB = playlistDB,
       _storage = storage,
       _preferences = preferences,
       super(const HomeDashboardState()) {
    final statsStream = _songRepository?.statsStream;
    if (statsStream != null) {
      _statsSubscription = statsStream.listen((_) {
        unawaited(refresh());
      });
    }
  }

  final SongCatalog? _songRepository;
  final PinnedPlaylistReader? _playlistDB;
  final AppStorage? _storage;
  final AppPreferences? _preferences;
  StreamSubscription<void>? _statsSubscription;
  int _loadGeneration = 0;

  Future<void> refresh() async {
    final generation = ++_loadGeneration;
    try {
      final repository = _songRepository;
      final period = state.activityPeriod;
      final recentAlbums = repository == null
          ? state.recentAlbums
          : await repository.getRecentlyPlayedAlbums(limit: 12);
      if (generation != _loadGeneration || isClosed) return;

      final pinnedPlaylists =
          await _playlistDB?.getPinnedPlaylists() ?? state.pinnedPlaylists;
      if (generation != _loadGeneration || isClosed) return;

      final nextState = state.copyWith(
        recentAlbums: recentAlbums,
        pinnedPlaylists: pinnedPlaylists,
        activitySummary:
            repository?.getListeningStats(period) ??
            ListeningStatsSummary(
              period: period,
              listeningDuration: state.activitySummary.listeningDuration,
              plays: state.activitySummary.plays,
            ),
        activitySeries:
            repository?.getListeningDailySeries(period) ?? state.activitySeries,
        sectionOrder: _resolveSectionOrder(),
      );
      emit(nextState);
    } catch (error, stack) {
      // The dashboard treats history and playlist highlights as optional.
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'HomeDashboardRefresh',
        ),
      );
    }
  }

  Future<void> setActivityPeriod(ListeningStatsPeriod period) async {
    if (state.activityPeriod == period) return;
    emit(state.copyWith(activityPeriod: period));
    await refresh();
  }

  List<String> _resolveSectionOrder() {
    final preferences = _preferences;
    if (preferences == null) {
      return resolveVisibleHomeSections(
        _storage == null ? null : AppStoragePreferences(_storage),
      );
    }
    final rawOrder = preferences.get<List<dynamic>>(
      PreferenceKey.homeSectionsOrder,
    );
    final rawHidden = preferences.get<List<dynamic>>(
      PreferenceKey.homeHiddenSections,
    );
    final hidden = rawHidden?.map((item) => item.toString()).toSet() ?? {};
    final validSections = defaultHomeSectionOrder.toSet();
    final ordered = <String>[];
    for (final item in rawOrder ?? const <dynamic>[]) {
      final section = item.toString();
      if (validSections.contains(section) && !ordered.contains(section)) {
        ordered.add(section);
      }
    }
    for (final section in defaultHomeSectionOrder) {
      if (!ordered.contains(section)) ordered.add(section);
    }
    final visible = ordered
        .where((section) => !hidden.contains(section))
        .toList();
    return visible.isEmpty ? defaultHomeSectionOrder : visible;
  }

  @override
  Future<void> close() async {
    await _statsSubscription?.cancel();
    await super.close();
  }
}
