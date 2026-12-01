import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/services/music_player.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:on_audio_query/on_audio_query.dart';

class _ControllableMusicPlayer implements MusicPlayer {
  final positionController = StreamController<Duration>.broadcast();
  final durationController = StreamController<Duration?>.broadcast();
  final shuffleController = StreamController<bool>.broadcast();
  final loopController = StreamController<LoopMode>.broadcast();
  final playingController = StreamController<bool>.broadcast();
  final indexController = StreamController<int?>.broadcast();
  final queueController = StreamController<List<SongModel>>.broadcast();
  final speedController = StreamController<double>.broadcast();

  Completer<void>? initCompleter;
  List<SongModel> currentQueue = [];
  int? songIndex;
  bool playingState = false;
  Duration posState = Duration.zero;
  Duration durState = Duration.zero;
  bool shuffleState = false;
  LoopMode loopState = LoopMode.off;

  @override
  Future<void> init() async {
    if (initCompleter != null) {
      await initCompleter!.future;
    }
  }

  @override
  Future<void> load(MediaItem mediaItem, List<SongModel> playlist) async {
    currentQueue = List.of(playlist);
    songIndex = currentQueue.indexWhere((s) => s.id.toString() == mediaItem.id);
    if (songIndex == -1) songIndex = 0;
    playingState = true;
    queueController.add(currentQueue);
    playingController.add(true);
    indexController.add(songIndex);
  }

  @override
  Future<void> moveInQueue(int oldIndex, int newIndex) async {
    final moved = currentQueue.removeAt(oldIndex);
    currentQueue.insert(newIndex, moved);
    queueController.add(List.of(currentQueue));
  }

  @override
  Future<void> removeFromQueue(int index) async {
    currentQueue.removeAt(index);
    queueController.add(List.of(currentQueue));
  }

  @override
  Future<void> setShuffleModeEnabled(bool enabled) async {
    shuffleState = enabled;
    shuffleController.add(enabled);
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    loopState = mode;
    loopController.add(mode);
  }

  @override
  bool isSkipSilenceEnabled() => false;

  @override
  MediaItem getMediaItemFromSong(SongModel song) => MediaItem(
    id: song.id.toString(),
    title: song.title,
    artist: song.artist,
    album: song.album,
    duration: Duration(milliseconds: song.duration ?? 0),
  );

  @override
  Stream<Duration> get position => positionController.stream;

  @override
  Stream<Duration?> get duration => durationController.stream;

  @override
  Stream<bool> get shuffleModeEnabled => shuffleController.stream;

  @override
  Stream<LoopMode> get loopMode => loopController.stream;

  @override
  Stream<bool> get playing => playingController.stream;

  @override
  Stream<int?> get currentIndex => indexController.stream;

  @override
  Stream<double> get speedStream => speedController.stream;

  @override
  Stream<List<SongModel>> get queueStream => queueController.stream;

  @override
  int? get currentSongIndex => songIndex;

  @override
  Duration get currentPosition => posState;

  @override
  Duration get currentDuration => durState;

  @override
  bool get isPlaying => playingState;

  @override
  bool get isShuffleEnabled => shuffleState;

  @override
  LoopMode get currentLoopMode => loopState;

  @override
  List<SongModel> get queue => currentQueue;

  @override
  List<SongModel> get playlist => currentQueue;

  @override
  int get queueSize => currentQueue.length;

  @override
  Future<void> dispose() async {
    await positionController.close();
    await durationController.close();
    await shuffleController.close();
    await loopController.close();
    await playingController.close();
    await indexController.close();
    await queueController.close();
    await speedController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

SongModel _song(int id, String title) => SongModel({
  '_id': id,
  'title': title,
  'artist': 'Artist $id',
  'album': 'Album $id',
  '_data': '/music/$id.mp3',
  '_uri': 'content://media/external/audio/media/$id',
  'duration': 180000,
});

void main() {
  group('PlayerBloc edge cases & concurrency', () {
    late _ControllableMusicPlayer player;
    late PlayerBloc bloc;

    setUp(() {
      player = _ControllableMusicPlayer();
      bloc = PlayerBloc(player);
    });

    tearDown(() async {
      await bloc.close();
      await player.dispose();
    });

    test(
      'tapping a song while PlayerInit is still in-flight is never overwritten by slow init()',
      () async {
        player.initCompleter = Completer<void>();
        final oldSaved = [_song(1, 'Old Saved Track')];
        final userTapped = [_song(2, 'User Tapped Track')];

        // Start cold-start init (slow).
        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);

        // User taps a song before init() finishes.
        bloc.add(
          PlayerLoadPlaylist(
            mediaItem: player.getMediaItemFromSong(userTapped.first),
            playlist: userTapped,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        // Now slow init finishes with old saved queue still referenced.
        player.currentQueue = oldSaved;
        player.songIndex = 0;
        player.initCompleter!.complete();
        await Future<void>.delayed(const Duration(milliseconds: 10));

        // User's tapped song must remain active!
        expect(bloc.state.currentSong?.id, '2');
        expect(bloc.state.currentSong?.title, 'User Tapped Track');
        expect(bloc.state.isPlaying, isTrue);
      },
    );

    test(
      'PlayerMoveInQueue keeps currentIndex tracking the playing song across reorders',
      () async {
        final songs = [_song(1, 'One'), _song(2, 'Two'), _song(3, 'Three')];
        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);

        bloc.add(
          PlayerLoadPlaylist(
            mediaItem: player.getMediaItemFromSong(songs[1]),
            playlist: songs,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.currentIndex, 1);

        // Move playing song from index 1 to index 0.
        bloc.add(const PlayerMoveInQueue(oldIndex: 1, newIndex: 0));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.currentIndex, 0);
        expect(bloc.state.playlist.map((s) => s.id).toList(), [2, 1, 3]);

        // Move song from index 2 to index 0 -> playing song shifts from 0 to 1.
        bloc.add(const PlayerMoveInQueue(oldIndex: 2, newIndex: 0));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.currentIndex, 1);
        expect(bloc.state.playlist.map((s) => s.id).toList(), [3, 2, 1]);
      },
    );

    test(
      'PlayerSetShuffle and PlayerSetLoopMode sync state from player streams',
      () async {
        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);

        bloc.add(const PlayerSetShuffle(true));
        bloc.add(const PlayerSetLoopMode(LoopMode.one));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.isShuffleEnabled, isTrue);
        expect(bloc.state.loopMode, LoopMode.one);
      },
    );

    test(
      'PlayerQueueChanged with empty list resets currentSong, position, and playing',
      () async {
        final songs = [_song(1, 'Only Song')];
        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          PlayerLoadPlaylist(
            mediaItem: player.getMediaItemFromSong(songs.first),
            playlist: songs,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.currentSong?.id, '1');

        player.queueController.add(const []);
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.playlist, isEmpty);
        expect(bloc.state.currentSong, isNull);
        expect(bloc.state.isPlaying, isFalse);
        expect(bloc.state.position, Duration.zero);
      },
    );
  });
}
