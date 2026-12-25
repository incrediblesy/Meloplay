import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Presentation/orchestration read contract implemented by SongRepository.
abstract interface class SongCatalog {
  Stream<void> get statsStream;
  bool isFavorite(String songId);
  Set<String> favoriteIdsSnapshot();
  Map<String, int> playCountsSnapshot();
  int getPlayCount(String songId);
  Future<SongModel?> getLastPlayedSong();
  Future<List<RecentAlbumEntry>> getRecentlyPlayedAlbums({int limit = 20});
  ListeningStatsSummary getListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  });
  ListeningStatsSummary getPreviousPeriodListeningStats(
    ListeningStatsPeriod period, {
    DateTime? now,
  });
  List<DailyListeningEntry> getListeningDailySeries(
    ListeningStatsPeriod period, {
    DateTime? now,
  });
  Map<String, int> getSongPlayCountsForPeriod(
    ListeningStatsPeriod period, {
    DateTime? now,
  });
  Future<List<SongModel>> getLibrarySongs();
  Future<bool> deleteSong(SongModel song);
  Future<void> clearListeningStats({
    bool clearLifetimePlayCounts = false,
    bool clearRecentlyPlayed = false,
  });
}
