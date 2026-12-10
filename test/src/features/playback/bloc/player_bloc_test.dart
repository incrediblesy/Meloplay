import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class _FakeMusicPlayer implements MusicPlayer {
  final positionController = StreamController<Duration>.broadcast();
  final durationController = StreamController<Duration?>.broadcast();
  final shuffleController = StreamController<bool>.broadcast();
  final loopController = StreamController<LoopMode>.broadcast();
  final playingController = StreamController<bool>.broadcast();
  final indexController = StreamController<int?>.broadcast();
  final queueController = StreamController<List<SongModel>>.broadcast();
  final speedController = StreamController<double>.broadcast();
  final processingStateController =
      StreamController<ProcessingState>.broadcast();

  int initCount = 0;
  int stopCount = 0;
  List<SongModel> currentQueue = [];
  int? songIndex;
  double currentSpeed = 1.0;
  bool skipSilence = false;
  bool shouldFailLoad = false;
  bool shouldFailInit = false;
  final Set<int> failedQueueSongIds = {};
  bool playingState = false;
  Duration posState = Duration.zero;
  Duration durState = Duration.zero;
  bool shuffleState = false;
  LoopMode loopState = LoopMode.off;

  @override
  Future<void> init() async {
    initCount++;
    if (shouldFailInit) {
      throw Exception('restore failed');
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    currentSpeed = speed;
    speedController.add(speed);
  }

  @override
  Future<void> setSkipSilenceEnabled(bool enabled) async {
    skipSilence = enabled;
  }

  @override
  bool isSkipSilenceEnabled() => skipSilence;

  @override
  Future<void> load(MediaItem mediaItem, List<SongModel> playlist) async {
    if (shouldFailLoad) {
      throw Exception('corrupt file');
    }
    currentQueue = List.of(playlist);
    queueController.add(currentQueue);
  }

  @override
  Future<void> stop() async {
    stopCount++;
    playingState = false;
  }

  @override
  MediaItem getMediaItemFromSong(SongModel song) {
    return MediaItem(
      id: song.id.toString(),
      title: song.title,
      artist: song.artist,
      album: song.album,
    );
  }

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
  Stream<double> get speedStream => speedController.stream;

  @override
  Stream<ProcessingState> get processingStateStream =>
      processingStateController.stream;

  @override
  int? get currentSongIndex => songIndex;

  @override
  MediaItem? get currentMediaItem => null;

  @override
  Stream<List<SongModel>> get queueStream => queueController.stream;

  @override
  List<SongModel> get queue => List.unmodifiable(currentQueue);

  @override
  Future<void> clearQueue() async {
    currentQueue = [];
    queueController.add(const []);
  }

  @override
  Future<void> addToQueue(SongModel song) async {
    if (failedQueueSongIds.contains(song.id)) {
      throw StateError('enqueue failed');
    }
    currentQueue.add(song);
    queueController.add(List.of(currentQueue));
  }

  @override
  Future<void> addToQueueNext(SongModel song) async {
    if (failedQueueSongIds.contains(song.id)) {
      throw StateError('enqueue failed');
    }
    final insertAt = songIndex == null ? 0 : songIndex! + 1;
    currentQueue.insert(insertAt.clamp(0, currentQueue.length).toInt(), song);
    queueController.add(List.of(currentQueue));
  }

  Future<void> disposeControllers() async {
    await positionController.close();
    await durationController.close();
    await shuffleController.close();
    await loopController.close();
    await playingController.close();
    await indexController.close();
    await queueController.close();
    await speedController.close();
    await processingStateController.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SongModel _song(int id, String title) => SongModel({
  '_id': id,
  'title': title,
  'artist': 'Artist $id',
  'album': 'Album $id',
  'duration': 180000,
  '_uri': 'content://media/external/audio/media/$id',
});

void main() {
  group('PlayerBloc', () {
    late _FakeMusicPlayer player;
    late PlayerBloc bloc;

    setUp(() {
      player = _FakeMusicPlayer();
      bloc = PlayerBloc(player);
    });

    tearDown(() async {
      await bloc.close();
      await player.disposeControllers();
    });

    test(
      'PlayerInit subscribes to streams and updates state via events',
      () async {
        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);

        expect(player.initCount, 1);

        player.durationController.add(const Duration(minutes: 3));
        player.shuffleController.add(true);
        player.loopController.add(LoopMode.all);
        player.playingController.add(true);
        player.positionController.add(const Duration(seconds: 42));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.duration, const Duration(minutes: 3));
        expect(bloc.state.isShuffleEnabled, true);
        expect(bloc.state.loopMode, LoopMode.all);
        expect(bloc.state.isPlaying, true);
        expect(bloc.state.position, const Duration(seconds: 42));
      },
    );

    test(
      'PlayerLoadPlaylist and PlayerIndexChanged handle bounds safely',
      () async {
        final songs = [_song(1, 'Track One'), _song(2, 'Track Two')];
        final firstItem = player.getMediaItemFromSong(songs.first);

        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);

        bloc.add(PlayerLoadPlaylist(mediaItem: firstItem, playlist: songs));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.playlist, songs);
        expect(bloc.state.currentIndex, 0);
        expect(bloc.state.currentSong?.title, 'Track One');

        // Valid index updates currentSong
        player.indexController.add(1);
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.currentIndex, 1);
        expect(bloc.state.currentSong?.title, 'Track Two');

        // Out-of-bounds index is ignored safely
        player.indexController.add(99);
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.currentIndex, 1);
        expect(bloc.state.currentSong?.title, 'Track Two');
      },
    );

    test(
      'StartSleepTimer and CancelSleepTimer toggle sleep timer state',
      () async {
        bloc.add(const StartSleepTimer(Duration(minutes: 5)));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.isSleepTimerActive, true);
        expect(bloc.state.sleepAtEndOfTrack, false);
        expect(bloc.state.sleepTimerRemaining, const Duration(minutes: 5));

        bloc.add(CancelSleepTimer());
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.isSleepTimerActive, false);
        expect(bloc.state.sleepTimerRemaining, isNull);
      },
    );

    test(
      'StartSleepTimerEndOfTrack stops playback when track index advances',
      () async {
        final songs = [_song(1, 'Track One'), _song(2, 'Track Two')];
        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);

        bloc.add(
          PlayerLoadPlaylist(
            mediaItem: player.getMediaItemFromSong(songs.first),
            playlist: songs,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        bloc.add(const StartSleepTimerEndOfTrack());
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.isSleepTimerActive, true);
        expect(bloc.state.sleepAtEndOfTrack, true);
        expect(bloc.state.sleepTimerRemaining, isNull);

        // Advancing to the next track triggers stop and clears sleep timer.
        player.indexController.add(1);
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.currentIndex, 1);
        expect(bloc.state.isSleepTimerActive, false);
        expect(bloc.state.sleepAtEndOfTrack, false);
        expect(player.stopCount, 1);
      },
    );

    test(
      'PlayerInit hydrates restored playlist and PlayerSetSpeed updates speed',
      () async {
        final songs = [_song(10, 'Restored Track'), _song(11, 'Second Track')];
        player.currentQueue = songs;
        player.songIndex = 1;

        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.playlist, songs);
        expect(bloc.state.currentIndex, 1);
        expect(bloc.state.currentSong?.title, 'Second Track');

        bloc.add(const PlayerSetSpeed(1.5));
        await Future<void>.delayed(Duration.zero);

        expect(player.currentSpeed, 1.5);
        expect(bloc.state.speed, 1.5);
      },
    );

    test(
      'PlayerSetSkipSilence and load error recovery update state cleanly',
      () async {
        bloc.add(const PlayerSetSkipSilence(true));
        await Future<void>.delayed(Duration.zero);
        expect(player.skipSilence, true);
        expect(bloc.state.skipSilence, true);

        player.shouldFailLoad = true;
        final songs = [_song(99, 'Broken Track')];
        bloc.add(
          PlayerLoadPlaylist(
            mediaItem: player.getMediaItemFromSong(songs.first),
            playlist: songs,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.isLoading, false);
        expect(bloc.state.errorMessage, contains('Broken Track'));
      },
    );

    test(
      'PlayerClearQueue clears playlist, currentSong, and playing state',
      () async {
        final songs = [_song(1, 'Track A')];
        bloc.add(
          PlayerLoadPlaylist(
            mediaItem: player.getMediaItemFromSong(songs.first),
            playlist: songs,
          ),
        );
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.currentSong, isNotNull);
        expect(bloc.state.playlist, hasLength(1));

        bloc.add(const PlayerClearQueue());
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.currentSong, isNull);
        expect(bloc.state.playlist, isEmpty);
        expect(bloc.state.isPlaying, isFalse);
      },
    );

    test(
      'enqueueSongs waits for each item and reports partial failures',
      () async {
        final songs = [
          _song(31, 'Track A'),
          _song(32, 'Track B'),
          _song(33, 'Track C'),
        ];
        player.failedQueueSongIds.add(32);

        final result = await bloc.enqueueSongs(songs, next: false);

        expect(result.succeeded, 2);
        expect(result.failed, 1);
        expect(player.currentQueue.map((song) => song.id), [31, 33]);
      },
    );

    test('PlayerInit stays subscribed even if init() throws and PlayerSyncState re-hydrates live state', () async {
      player.shouldFailInit = true;
      bloc.add(PlayerInit());
      await Future<void>.delayed(Duration.zero);

      // Streams must still be live even though init() threw.
      player.playingController.add(true);
      player.positionController.add(const Duration(seconds: 12));
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isPlaying, isTrue);
      expect(bloc.state.position, const Duration(seconds: 12));

      // Simulate app resume after background playback advanced to track 2.
      final songs = [_song(1, 'Track A'), _song(2, 'Track B')];
      player.currentQueue = songs;
      player.songIndex = 1;
      player.playingState = true;
      player.posState = const Duration(seconds: 45);
      player.durState = const Duration(minutes: 3);

      bloc.add(const PlayerSyncState());
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.currentIndex, 1);
      expect(bloc.state.currentSong?.id, '2');
      expect(bloc.state.currentSong?.title, 'Track B');
      expect(bloc.state.isPlaying, isTrue);
      expect(bloc.state.position, const Duration(seconds: 45));
      expect(bloc.state.duration, const Duration(minutes: 3));
    });
  });
}
