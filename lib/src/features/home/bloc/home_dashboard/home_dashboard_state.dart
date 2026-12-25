import 'package:equatable/equatable.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/features/playlists/data/models/playlist_model.dart';

import 'package:meloplay/src/shared/presentation/config/home_sections_config.dart';

export 'package:meloplay/src/shared/presentation/config/home_sections_config.dart'
    show defaultHomeSectionOrder;

class HomeDashboardState extends Equatable {
  const HomeDashboardState({
    this.recentAlbums = const [],
    this.pinnedPlaylists = const [],
    this.activityPeriod = ListeningStatsPeriod.week,
    this.activitySummary = const ListeningStatsSummary(
      period: ListeningStatsPeriod.week,
      listeningDuration: Duration.zero,
      plays: 0,
    ),
    this.activitySeries = const [],
    this.sectionOrder = defaultHomeSectionOrder,
  });

  final List<RecentAlbumEntry> recentAlbums;
  final List<Playlist> pinnedPlaylists;
  final ListeningStatsPeriod activityPeriod;
  final ListeningStatsSummary activitySummary;
  final List<DailyListeningEntry> activitySeries;
  final List<String> sectionOrder;

  HomeDashboardState copyWith({
    List<RecentAlbumEntry>? recentAlbums,
    List<Playlist>? pinnedPlaylists,
    ListeningStatsPeriod? activityPeriod,
    ListeningStatsSummary? activitySummary,
    List<DailyListeningEntry>? activitySeries,
    List<String>? sectionOrder,
  }) => HomeDashboardState(
    recentAlbums: recentAlbums ?? this.recentAlbums,
    pinnedPlaylists: pinnedPlaylists ?? this.pinnedPlaylists,
    activityPeriod: activityPeriod ?? this.activityPeriod,
    activitySummary: activitySummary ?? this.activitySummary,
    activitySeries: activitySeries ?? this.activitySeries,
    sectionOrder: sectionOrder ?? this.sectionOrder,
  );

  @override
  List<Object?> get props => [
    recentAlbums,
    pinnedPlaylists,
    activityPeriod,
    activitySummary,
    activitySeries,
    sectionOrder,
  ];
}
