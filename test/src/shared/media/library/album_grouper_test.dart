import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/shared/media/library/album_grouper.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';

void main() {
  group('AlbumGrouper', () {
    test('normalizes Windows and POSIX album roots consistently', () {
      expect(
        AlbumGrouper.albumRootDirLower(r'C:\Music\Release\Disc 1\01.mp3'),
        'c:/music/release',
      );
      expect(
        AlbumGrouper.albumRootDirLower('/music/release/Disc 2/01.mp3'),
        '/music/release',
      );
      expect(
        AlbumGrouper.albumRootDirLower(r'\\server\share\release\01.mp3'),
        '//server/share/release',
      );
    });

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

    test('keeps distinct editions with identical title and artist separate (different folders or years)', () {
      final songs = [
        SongModel({
          '_id': 40,
          'title': 'Speak to Me',
          'artist': 'Pink Floyd',
          'album_artist': 'Pink Floyd',
          'album': 'The Dark Side of the Moon',
          'album_id': 401,
          'year': 1973,
          '_data': '/music/pf/dsotm_1973/01.mp3',
        }),
        SongModel({
          '_id': 41,
          'title': 'Speak to Me (2023 Remaster)',
          'artist': 'Pink Floyd',
          'album_artist': 'Pink Floyd',
          'album': 'The Dark Side of the Moon',
          'album_id': 402,
          'year': 2023,
          '_data': '/music/pf/dsotm_2023/01.mp3',
        }),
      ];

      final albums = AlbumGrouper.group(songs);
      expect(albums.length, 2);
      expect(albums[0].groupKey, isNot(equals(albums[1].groupKey)));

      // Recently played albums keeps both editions with distinct groupKeys.
      final recent = ListeningStatsTracker.deriveRecentAlbums(songs);
      expect(recent.length, 2);
      expect(recent[0].groupKey, isNot(equals(recent[1].groupKey)));
    });

    test('unifies multi-disc compilations under one album root in disc then track order', () {
      final songs = [
        SongModel({
          '_id': 51,
          'title': 'Disc 2 Opener',
          'artist': 'Artist C',
          'album': 'Summer Hits',
          'album_id': 502,
          'disc_number': '2/2',
          'track': 1,
          '_data': '/music/compilations/summer_hits/Disc 2/01.mp3',
        }),
        SongModel({
          '_id': 50,
          'title': 'Disc 1 Track 2',
          'artist': 'Artist B',
          'album': 'Summer Hits',
          'album_id': 501,
          'disc_number': '1/2',
          'track': 2,
          '_data': '/music/compilations/summer_hits/Disc 1/02.mp3',
        }),
        SongModel({
          '_id': 49,
          'title': 'Disc 1 Track 1',
          'artist': 'Artist A',
          'album': 'Summer Hits',
          'album_id': 501,
          'disc_number': '1/2',
          'track': 1,
          '_data': '/music/compilations/summer_hits/Disc 1/01.mp3',
        }),
      ];

      final albums = AlbumGrouper.group(songs);
      expect(albums.length, 1);
      expect(albums.single.isCompilation, isTrue);
      expect(albums.single.album.artist, AlbumGrouper.variousArtistsLabel);
      expect(albums.single.songs.map((s) => s.id).toList(), [49, 50, 51]);
      expect(albums.single.albumIds, {501, 502});
    });

    test('does not mix albums sharing one folder into a compilation', () {
      final songs = [
        SongModel({
          '_id': 60,
          'title': 'One',
          'artist': 'Artist A',
          'album': 'Album A',
          'album_id': 601,
          '_data': '/music/multi/01.mp3',
        }),
        SongModel({
          '_id': 61,
          'title': 'Two',
          'artist': 'Artist B',
          'album': 'Album B',
          'album_id': 602,
          '_data': '/music/multi/02.mp3',
        }),
      ];

      final albums = AlbumGrouper.group(songs);
      expect(albums.length, 2);
      expect(albums.any((a) => a.isCompilation), isFalse);
      expect(albums.map((a) => a.album.artist).toSet(), {
        'Artist A',
        'Artist B',
      });
    });

    test(
      'keeps album together when track years are mixed or partially missing',
      () {
        final songs = [
          SongModel({
            '_id': 70,
            'title': 'Track 1',
            'artist': 'Band',
            'album': 'Mixed Years',
            'album_id': 701,
            'year': 2001,
            '_data': '/music/mixed/01.mp3',
          }),
          SongModel({
            '_id': 71,
            'title': 'Track 2',
            'artist': 'Band',
            'album': 'Mixed Years',
            'album_id': 701,
            'year': 2005,
            '_data': '/music/mixed/02.mp3',
          }),
          SongModel({
            '_id': 72,
            'title': 'Track 3',
            'artist': 'Band',
            'album': 'Mixed Years',
            'album_id': 701,
            '_data': '/music/mixed/03.mp3',
          }),
        ];

        final albums = AlbumGrouper.group(songs);
        expect(albums.length, 1);
        expect(albums.single.songs.map((s) => s.id).toList(), [70, 71, 72]);
      },
    );
  });
}
