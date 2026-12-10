import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';
import 'package:meloplay/src/features/listening_history/presentation/most_played_page.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

import '../../../../helpers/fake_storage.dart';

class _FakeAudioQuery implements MediaLibrary {
  _FakeAudioQuery(this.songs);
  final List<SongModel> songs;

  @override
  Future<List<SongModel>> querySongs({
    SongSortField sortBy = SongSortField.title,
    SortOrder order = SortOrder.ascending,
  }) async => songs;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakePlaylistDB implements PlaylistDB {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MinimalMusicPlayer implements MusicPlayer {
  @override
  Future<void> init() async {}
  @override
  Stream<Duration> get position => const Stream.empty();
  @override
  Stream<Duration?> get duration => const Stream.empty();
  @override
  Stream<bool> get shuffleModeEnabled => const Stream.empty();
  @override
  Stream<LoopMode> get loopMode => const Stream.empty();
  @override
  Stream<bool> get playing => const Stream.empty();
  @override
  Stream<int?> get currentIndex => const Stream.empty();
  @override
  Stream<double> get speedStream => const Stream.empty();
  @override
  Stream<List<SongModel>> get queueStream => const Stream.empty();
  @override
  List<SongModel> get queue => const [];
  @override
  int? get currentSongIndex => null;
  @override
  bool isSkipSilenceEnabled() => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SongModel _song({
  required int id,
  required String title,
  required String artist,
  required String album,
  required int durationMs,
}) => SongModel({
  '_id': id,
  'title': title,
  'artist': artist,
  'album': album,
  '_data': '/music/$id.mp3',
  'duration': durationMs,
});

Widget _wrapWithApp(Widget child, PlayerBloc playerBloc) {
  return BlocProvider<PlayerBloc>.value(
    value: playerBloc,
    child: MaterialApp(
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [AppLocalizations.delegate],
      home: child,
    ),
  );
}

void main() {
  group('MostPlayedPage', () {
    late PlayerBloc playerBloc;

    setUp(() {
      playerBloc = PlayerBloc(_MinimalMusicPlayer());
    });

    tearDown(() async {
      await playerBloc.close();
    });

    testWidgets('shows empty state when no tracks have been played', (
      tester,
    ) async {
      final repo = SongRepository(
        storage: FakeAppStorage(),
        audioQuery: _FakeAudioQuery(const []),
        playlistDb: _FakePlaylistDB(),
      );

      await tester.pumpWidget(
        _wrapWithApp(MostPlayedPage(repository: repo), playerBloc),
      );
      await tester.pumpAndSettle();

      expect(find.text('No listening history yet'), findsOneWidget);
    });

    testWidgets(
      'weights total plays, listening time, top artist, and top album by play count',
      (tester) async {
        final storage = FakeAppStorage();
        final songs = [
          _song(
            id: 1,
            title: 'Hit Song',
            artist: 'Artist Alpha',
            album: 'Album Alpha',
            durationMs: 3 * 60 * 1000, // 3 min
          ),
          _song(
            id: 2,
            title: 'Side Track 1',
            artist: 'Artist Beta',
            album: 'Album Beta',
            durationMs: 2 * 60 * 1000, // 2 min
          ),
          _song(
            id: 3,
            title: 'Side Track 2',
            artist: 'Artist Beta',
            album: 'Album Beta',
            durationMs: 2 * 60 * 1000, // 2 min
          ),
        ];

        final repo = SongRepository(
          storage: storage,
          audioQuery: _FakeAudioQuery(songs),
          playlistDb: _FakePlaylistDB(),
        );

        // Artist Alpha has 1 song played 10 times (30 min).
        for (var i = 0; i < 10; i++) {
          await repo.incrementPlayCount('1');
        }
        // Artist Beta has 2 songs played 1 time each (4 min total).
        await repo.incrementPlayCount('2');
        await repo.incrementPlayCount('3');
        // Deleted ghost song not in library should NOT inflate total plays.
        for (var i = 0; i < 5; i++) {
          await repo.incrementPlayCount('999');
        }

        await tester.pumpWidget(
          _wrapWithApp(MostPlayedPage(repository: repo), playerBloc),
        );
        await tester.pumpAndSettle();

        // 3 library songs, 12 total plays (ignoring 5 ghost plays)
        expect(find.textContaining('3 songs'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
        // Weighted listening time: 3*10 + 2*1 + 2*1 = 34 min (NOT 7 min)
        expect(find.text('34 min'), findsOneWidget);
        expect(find.text('Estimated track time'), findsOneWidget);
        // Weighted top artist/album: Artist Alpha (10 plays > 2 plays)
        expect(find.text('Artist Alpha'), findsWidgets);
        expect(find.text('Album Alpha'), findsOneWidget);
        // Per-track play count badges on rows
        expect(find.text('10×'), findsOneWidget);
        expect(find.text('1×'), findsNWidgets(2));
      },
    );
  });
}
