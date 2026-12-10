import 'package:meloplay/src/shared/media/library/album_grouper.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';

typedef RankedArtist = ({ArtistModel artist, int plays});
typedef RankedAlbum = ({AlbumModel album, int plays});

class ListeningInsights {
  const ListeningInsights({
    required this.summary,
    required this.previousSummary,
    required this.series,
    required this.tracks,
    required this.counts,
    required this.artists,
    required this.albums,
  });

  final ListeningStatsSummary summary;
  final ListeningStatsSummary previousSummary;
  final List<DailyListeningEntry> series;
  final List<SongModel> tracks;
  final Map<String, int> counts;
  final List<RankedArtist> artists;
  final List<RankedAlbum> albums;

  static Future<ListeningInsights> load(
    SongRepository repository,
    ListeningStatsPeriod period, {
    int trackLimit = 10,
  }) async {
    final now = DateTime.now();
    final summary = repository.getListeningStats(period, now: now);
    final previous = repository.getPreviousPeriodListeningStats(
      period,
      now: now,
    );
    final series = repository.getListeningDailySeries(period, now: now);
    final counts = repository.getSongPlayCountsForPeriod(period, now: now);
    final library = counts.isEmpty
        ? <SongModel>[]
        : await repository.getLibrarySongs();
    int plays(SongModel song) => counts[song.id.toString()] ?? 0;
    final played = library.where((song) => plays(song) > 0).toList()
      ..sort((a, b) => plays(b).compareTo(plays(a)));
    final artistTracks = <Object, List<SongModel>>{};
    final artistIdsByName = <String, Set<int>>{};
    for (final song in library) {
      final name = (song.artist ?? '').trim().toLowerCase();
      final id = song.artistId ?? 0;
      if (id > 0) artistIdsByName.putIfAbsent(name, () => {}).add(id);
    }
    for (final song in played) {
      final name = (song.artist ?? '').trim().toLowerCase();
      if (name.isEmpty || name == '<unknown>') continue;
      final ids = artistIdsByName[name];
      final id = song.artistId ?? 0;
      final identity = id > 0 ? id : (ids?.length == 1 ? ids!.single : name);
      artistTracks.putIfAbsent(identity, () => []).add(song);
    }
    final albums = <RankedAlbum>[];
    final albumKeysBySong = <int, String>{};
    for (final group in AlbumGrouper.group(library)) {
      if (group.album.album == AlbumGrouper.unknownAlbumLabel) continue;
      final total = group.songs.fold<int>(0, (sum, song) => sum + plays(song));
      if (total == 0) continue;
      albums.add((album: group.album, plays: total));
      for (final song in group.songs) {
        albumKeysBySong[song.id] = group.groupKey;
      }
    }
    albums.sort((a, b) => b.plays.compareTo(a.plays));
    final artists = artistTracks.entries.map<RankedArtist>((entry) {
      final songs = entry.value;
      return (
        artist: ArtistModel({
          '_id': entry.key is int ? entry.key : 0,
          'artist': songs.first.artist!.trim(),
          'number_of_tracks': songs.length,
          'number_of_albums': songs
              .map((song) => albumKeysBySong[song.id])
              .whereType<String>()
              .toSet()
              .length,
        }),
        plays: songs.fold<int>(0, (sum, song) => sum + plays(song)),
      );
    }).toList()..sort((a, b) => b.plays.compareTo(a.plays));
    return ListeningInsights(
      summary: summary,
      previousSummary: previous,
      series: series,
      tracks: played.take(trackLimit).toList(),
      counts: counts,
      artists: artists.take(5).toList(),
      albums: albums.take(5).toList(),
    );
  }
}
