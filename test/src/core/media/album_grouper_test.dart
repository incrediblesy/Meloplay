import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/core/media/album_grouper.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/audio/listening_stats.dart';

void main() {
  group('AlbumGrouper', () {
    test('groups tracks by albumArtist even when track artists differ', () {
      final songs = [
        SongModel({
          '_id': 1,
          'title': 'Track 1',
          'artist': 'Daft Punk feat. Pharrell',
          'album_artist': 'Daft Punk',
          'album': 'Random Access Memories',
          'album_id': 10,
          'track': 1,
          '_data': '/music/ram/01.mp3',
        }),
        SongModel({
          '_id': 2,
          'title': 'Track 2',
          'artist': 'Daft Punk feat. Julian Casablancas',
          'album_artist': 'Daft Punk',
          'album': 'Random Access Memories',
          'album_id': 11,
          'track': 2,
          '_data': '/music/ram/02.mp3',
        }),
      ];

      final albums = AlbumGrouper.group(songs);
      expect(albums.length, 1);
      expect(albums.single.album.album, 'Random Access Memories');
      expect(albums.single.album.artist, 'Daft Punk');
      expect(albums.single.isCompilation, isFalse);
      expect(albums.single.songs.map((s) => s.id).toList(), [1, 2]);
    });

    test('detects multi-artist compilations under Various Artists', () {
      final songs = [
        SongModel({
          '_id': 10,
          'title': 'Song A',
          'artist': 'Artist One',
          'album': 'Drive Soundtrack',
          'album_id': 50,
          'track': 1,
          '_data': '/music/drive/01.mp3',
        }),
        SongModel({
          '_id': 11,
          'title': 'Song B',
          'artist': 'Artist Two',
          'album': 'Drive Soundtrack',
          'album_id': 50,
          'track': 2,
          '_data': '/music/drive/02.mp3',
        }),
      ];

      final albums = AlbumGrouper.group(songs);
      expect(albums.length, 1);
      expect(albums.single.isCompilation, isTrue);
      expect(albums.single.album.artist, AlbumGrouper.variousArtistsLabel);
      expect(albums.single.songs.length, 2);
    });

    test('isolates same-title album collisions from different artists', () {
      final songs = [
        SongModel({
          '_id': 20,
          'title': 'Bohemian Rhapsody',
          'artist': 'Queen',
          'album': 'Greatest Hits',
          'album_id': 100,
          '_data': '/music/queen/gh/01.mp3',
        }),
        SongModel({
          '_id': 21,
          'title': 'Rocket Man',
          'artist': 'Elton John',
          'album': 'Greatest Hits',
          'album_id': 200,
          '_data': '/music/elton/gh/01.mp3',
        }),
      ];

      final albums = AlbumGrouper.group(songs);
      expect(albums.length, 2);
      expect(albums.map((a) => a.album.artist).toSet(), {
        'Queen',
        'Elton John',
      });
      expect(albums[0].groupKey, isNot(equals(albums[1].groupKey)));

      // Home recently played albums preserves both distinct albums.
      final recent = ListeningStatsTracker.deriveRecentAlbums(songs);
      expect(recent.length, 2);
      expect(recent.map((r) => r.artistName).toList(), ['Queen', 'Elton John']);
    });

    test('unifies multi-disc album and orders by disc then track', () {
      final songs = [
        SongModel({
          '_id': 31,
          'title': 'Disc 2 Track 1',
          'artist': 'Pink Floyd',
          'album_artist': 'Pink Floyd',
          'album': 'The Wall',
          'album_id': 302,
          'disc_number': '2/2',
          'track': 1,
          '_data': '/music/wall/d2/01.mp3',
        }),
        SongModel({
          '_id': 30,
          'title': 'Disc 1 Track 2',
          'artist': 'Pink Floyd',
          'album_artist': 'Pink Floyd',
          'album': 'The Wall',
          'album_id': 301,
          'disc_number': '1/2',
          'track': 2,
          '_data': '/music/wall/d1/02.mp3',
        }),
        SongModel({
          '_id': 29,
          'title': 'Disc 1 Track 1',
          'artist': 'Pink Floyd',
          'album_artist': 'Pink Floyd',
          'album': 'The Wall',
          'album_id': 301,
          'disc_number': '1/2',
          'track': 1,
          '_data': '/music/wall/d1/01.mp3',
        }),
      ];

      final albums = AlbumGrouper.group(songs);
      expect(albums.length, 1);
      expect(albums.single.songs.map((s) => s.id).toList(), [29, 30, 31]);
      expect(albums.single.albumIds, {301, 302});
    });
  });
}
