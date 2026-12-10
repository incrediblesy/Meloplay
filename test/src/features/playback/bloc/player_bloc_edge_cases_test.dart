import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class _ControllableMusicPlayer implements MusicPlayer {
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

  Completer<void>? initCompleter;
  Completer<void>? loadCompleter;
  bool throwOnMoveInQueue = false;
  bool throwOnRemoveFromQueue = false;
  List<SongModel> currentQueue = [];
  int? songIndex;
  MediaItem? authoritativeMediaItem;
  bool playingState = false;
  Duration posState = Duration.zero;
  Duration durState = Duration.zero;
  bool shuffleState = false;
  LoopMode loopState = LoopMode.off;
  int seekToPreviousCalls = 0;
  int stopCalls = 0;
  Duration? lastSeekPosition;

  @override
  Future<void> init() async {
    if (initCompleter != null) {
      await initCompleter!.future;
    }
  }

  @override
  Future<void> seek(Duration position, {int? index}) async {
    lastSeekPosition = position;
    posState = position;
    positionController.add(position);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    playingState = false;
    playingController.add(false);
  }

  @override
  Future<void> seekToPrevious() async {
    seekToPreviousCalls++;
  }

  int _fakeLoadGeneration = 0;

  @override
  Future<void> clearQueue() async {
    _fakeLoadGeneration++;
    currentQueue = [];
    songIndex = null;
    playingState = false;
    queueController.add(const []);
    playingController.add(false);
  }

  @override
  Future<void> load(MediaItem mediaItem, List<SongModel> playlist) async {
    final gen = ++_fakeLoadGeneration;
    if (loadCompleter != null) {
      await loadCompleter!.future;
    }
    if (gen != _fakeLoadGeneration) return;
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
    if (throwOnMoveInQueue) {
      throw StateError('Simulated ExoPlayer move failure');
    }
    final moved = currentQueue.removeAt(oldIndex);
    currentQueue.insert(newIndex, moved);
    queueController.add(List.of(currentQueue));
  }

  @override
  Future<void> removeFromQueue(int index) async {
    if (throwOnRemoveFromQueue) {
      throw StateError('Simulated ExoPlayer remove failure');
    }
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
  Stream<ProcessingState> get processingStateStream =>
      processingStateController.stream;

  @override
  Stream<List<SongModel>> get queueStream => queueController.stream;

  @override
  int? get currentSongIndex => songIndex;

  @override
  MediaItem? get currentMediaItem => authoritativeMediaItem;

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
    await processingStateController.close();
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

    test('tapping a song while PlayerInit is still in-flight is never overwritten by slow init()', () async {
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
    });

    test('PlayerMoveInQueue keeps currentIndex tracking the playing song across reorders', () async {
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
    });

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

    test('PlayerQueueChanged with empty list resets currentSong, position, and playing', () async {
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
    });

    test('PlayerPrevious restarts track when past threshold, skips when under threshold, and forceSkip always skips', () async {
      final songs = [_song(1, 'Track A'), _song(2, 'Track B')];
      bloc.add(PlayerInit());
      await Future<void>.delayed(Duration.zero);
      bloc.add(
        PlayerLoadPlaylist(
          mediaItem: player.getMediaItemFromSong(songs[1]),
          playlist: songs,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      // Past threshold (5s > 3s): default Back button restarts track.
      player.posState = const Duration(seconds: 5);
      bloc.add(const PlayerPrevious());
      await Future<void>.delayed(Duration.zero);
      expect(player.lastSeekPosition, Duration.zero);
      expect(player.seekToPreviousCalls, 0);

      // Under threshold (1s <= 3s): default Back button skips previous.
      player.posState = const Duration(seconds: 1);
      bloc.add(const PlayerPrevious());
      await Future<void>.delayed(Duration.zero);
      expect(player.seekToPreviousCalls, 1);

      // Swipe gesture (forceSkip: true) past threshold: always skips previous.
      player.posState = const Duration(seconds: 25);
      bloc.add(const PlayerPrevious(forceSkip: true));
      await Future<void>.delayed(Duration.zero);
      expect(player.seekToPreviousCalls, 2);
    });

    test('PlayerIndexChanged ignores stale/random index when authoritative currentMediaItem disagrees (pause glitch guard)', () async {
      final songs = [
        _song(1, 'Track A'),
        _song(2, 'Track B'),
        _song(3, 'Track C'),
      ];
      bloc.add(PlayerInit());
      await Future<void>.delayed(Duration.zero);
      bloc.add(
        PlayerLoadPlaylist(
          mediaItem: player.getMediaItemFromSong(songs[1]),
          playlist: songs,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.currentSong?.id, '2');

      // Player holds Track B authoritatively, but emits transient index 0 on pause.
      player.authoritativeMediaItem = player.getMediaItemFromSong(songs[1]);
      player.indexController.add(0);
      await Future<void>.delayed(Duration.zero);

      // UI must stay locked on Track B, NOT jump to Track A!
      expect(bloc.state.currentIndex, 1);
      expect(bloc.state.currentSong?.id, '2');
    });

    test('PlayerQueueChanged reconciles currentIndex when removing a song before the active track', () async {
      final songs = [_song(1, 'A'), _song(2, 'B'), _song(3, 'C')];
      bloc.add(PlayerInit());
      await Future<void>.delayed(Duration.zero);
      bloc.add(
        PlayerLoadPlaylist(
          mediaItem: player.getMediaItemFromSong(songs[2]),
          playlist: songs,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.currentIndex, 2);

      // Simulate removing index 0 (song A) while playing song C.
      player.songIndex = 1;
      await player.removeFromQueue(0);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.playlist.map((s) => s.id).toList(), [2, 3]);
      expect(bloc.state.currentIndex, 1);
      expect(bloc.state.currentSong?.id, '3');
    });

    test('ProcessingState.completed with LoopMode.off clears isPlaying and sleepAtEndOfTrack', () async {
      final songs = [_song(1, 'Last Track')];
      bloc.add(PlayerInit());
      await Future<void>.delayed(Duration.zero);
      bloc.add(
        PlayerLoadPlaylist(
          mediaItem: player.getMediaItemFromSong(songs.first),
          playlist: songs,
        ),
      );
      bloc.add(const StartSleepTimerEndOfTrack());
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.isPlaying, isTrue);
      expect(bloc.state.sleepAtEndOfTrack, isTrue);

      player.processingStateController.add(ProcessingState.completed);
      await Future<void>.delayed(Duration.zero);

      expect(bloc.state.isPlaying, isFalse);
      expect(bloc.state.sleepAtEndOfTrack, isFalse);
      expect(bloc.state.isSleepTimerActive, isFalse);
      expect(player.stopCalls, 1);
    });

    test(
      'sleepAtEndOfTrack triggers on LoopMode.one position wrap-around',
      () async {
        final songs = [_song(1, 'Looped Track')];
        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          PlayerLoadPlaylist(
            mediaItem: player.getMediaItemFromSong(songs.first),
            playlist: songs,
          ),
        );
        bloc.add(const PlayerSetLoopMode(LoopMode.one));
        bloc.add(const StartSleepTimerEndOfTrack());
        await Future<void>.delayed(Duration.zero);

        player.positionController.add(const Duration(seconds: 25));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.sleepAtEndOfTrack, isTrue);

        // Track loops back to 0:00.
        player.positionController.add(Duration.zero);
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.sleepAtEndOfTrack, isFalse);
        expect(bloc.state.isSleepTimerActive, isFalse);
        expect(player.stopCalls, 1);
      },
    );

    test('PlayerMoveInQueue reverts optimistic UI reorder and reports error when engine fails', () async {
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
      expect(bloc.state.playlist.map((s) => s.id).toList(), [1, 2, 3]);

      player.throwOnMoveInQueue = true;
      bloc.add(const PlayerMoveInQueue(oldIndex: 1, newIndex: 0));
      await Future<void>.delayed(Duration.zero);

      // Must revert back to authoritative engine order and keep playing song intact.
      expect(bloc.state.playlist.map((s) => s.id).toList(), [1, 2, 3]);
      expect(bloc.state.currentIndex, 1);
      expect(bloc.state.currentSong?.id, '2');
      expect(bloc.state.isPlaying, isTrue);
      expect(bloc.state.errorMessage, isNotNull);
    });

    test(
      'PlayerRemoveFromQueue failure resyncs state without crashing the BLoC',
      () async {
        final songs = [_song(1, 'One'), _song(2, 'Two')];
        bloc.add(PlayerInit());
        await Future<void>.delayed(Duration.zero);
        bloc.add(
          PlayerLoadPlaylist(
            mediaItem: player.getMediaItemFromSong(songs[0]),
            playlist: songs,
          ),
        );
        await Future<void>.delayed(Duration.zero);

        player.throwOnRemoveFromQueue = true;
        bloc.add(const PlayerRemoveFromQueue(1));
        await Future<void>.delayed(Duration.zero);

        expect(bloc.state.playlist.map((s) => s.id).toList(), [1, 2]);
        expect(bloc.state.errorMessage, isNotNull);

        // Subsequent valid commands still work after an engine failure.
        player.throwOnRemoveFromQueue = false;
        bloc.add(const PlayerRemoveFromQueue(1));
        await Future<void>.delayed(Duration.zero);
        expect(bloc.state.playlist.map((s) => s.id).toList(), [1]);
      },
    );

    test('PlayerClearQueue during in-flight PlayerLoadPlaylist prevents stale load from overwriting cleared state', () async {
      final songs = [_song(1, 'Slow Track')];
      bloc.add(PlayerInit());
      await Future<void>.delayed(Duration.zero);

      player.loadCompleter = Completer<void>();
      bloc.add(
        PlayerLoadPlaylist(
          mediaItem: player.getMediaItemFromSong(songs.first),
          playlist: songs,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      bloc.add(const PlayerClearQueue());
      await Future<void>.delayed(Duration.zero);

      // Complete the earlier in-flight load.
      player.loadCompleter!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Clear wins over the superseded load.
      expect(bloc.state.playlist, isEmpty);
      expect(bloc.state.currentSong, isNull);
    });
  });
}
