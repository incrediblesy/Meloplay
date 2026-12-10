import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/features/home/bloc/home_dashboard/home_dashboard_state.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';

class HomeDashboardCubit extends Cubit<HomeDashboardState> {
  HomeDashboardCubit({
    SongRepository? songRepository,
    PlaylistDB? playlistDB,
    AppStorage? storage,
  }) : _songRepository = songRepository,
       _playlistDB = playlistDB,
       _storage = storage,
       super(const HomeDashboardState()) {
    final statsStream = _songRepository?.statsStream;
    if (statsStream != null) {
      _statsSubscription = statsStream.listen((_) {
        unawaited(refresh());
      });
    }
  }

  final SongRepository? _songRepository;
  final PlaylistDB? _playlistDB;
  final AppStorage? _storage;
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
    } catch (_) {
      // The dashboard treats history and playlist highlights as optional.
    }
  }

  Future<void> setActivityPeriod(ListeningStatsPeriod period) async {
    if (state.activityPeriod == period) return;
    emit(state.copyWith(activityPeriod: period));
    await refresh();
  }

  List<String> _resolveSectionOrder() {
    final storage = _storage;
    if (storage == null) return defaultHomeSectionOrder;

    final rawOrder = storage.getNullable<List<dynamic>>(
      HiveBox.homeSectionsOrderKey,
    );
    final rawHidden = storage.getNullable<List<dynamic>>(
      HiveBox.homeHiddenSectionsKey,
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
