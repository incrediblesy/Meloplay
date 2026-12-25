import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/playback/engine/just_audio_player.dart';
import 'package:meloplay/src/features/listening_history/data/listening_stats.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/features/backup/data/backup_service.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/services/storage/playback_activity_spool.dart';
import 'package:meloplay/src/features/playlists/data/storage/playlist_db.dart';
import 'package:meloplay/src/core/storage/storage_mutation_coordinator.dart';
import 'package:meloplay/src/features/library/data/repositories/song_repository.dart';

import '../../../../helpers/fake_storage.dart';

class _StubAudioPlayer implements AudioPlayer {
  _StubAudioPlayer({this.duration = const Duration(minutes: 3)});

  final _indexController = StreamController<int?>.broadcast();
  final _playingController = StreamController<bool>.broadcast();
  final _processingController = StreamController<ProcessingState>.broadcast();
  final _positionController = StreamController<Duration>.broadcast();
  final _durationController = StreamController<Duration?>.broadcast();
  final _loopController = StreamController<LoopMode>.broadcast();
  final _shuffleController = StreamController<bool>.broadcast();
  final _speedController = StreamController<double>.broadcast();
  final _sequenceController = StreamController<SequenceState>.broadcast();
  final _playbackEventController = StreamController<PlaybackEvent>.broadcast();

  final List<double> recordedVolumes = [];
  int? _currentIndex;
  bool _playing = false;
  ProcessingState _processingState = ProcessingState.ready;
  LoopMode _loopMode = LoopMode.off;
  bool _shuffle = false;
  Duration _position = Duration.zero;
  List<IndexedAudioSource> _sources = const [];

  void emitIndex(int? index) {
    _currentIndex = index;
    _indexController.add(index);
  }

  void emitPosition(Duration position) {
    _position = position;
    _positionController.add(position);
  }

  void emitPlayback({required bool playing, required ProcessingState state}) {
    _playing = playing;
    _processingState = state;
    _processingController.add(state);
  }

  @override
  Stream<int?> get currentIndexStream => _indexController.stream;
  @override
  Stream<bool> get playingStream => _playingController.stream;
  @override
  Stream<ProcessingState> get processingStateStream =>
      _processingController.stream;
  @override
  Stream<Duration> get positionStream => _positionController.stream;
  @override
  Stream<Duration?> get durationStream => _durationController.stream;
  @override
  Stream<LoopMode> get loopModeStream => _loopController.stream;
  @override
  Stream<bool> get shuffleModeEnabledStream => _shuffleController.stream;
  @override
  Stream<double> get speedStream => _speedController.stream;
  @override
  Stream<SequenceState> get sequenceStateStream => _sequenceController.stream;
  @override
  Stream<PlaybackEvent> get playbackEventStream =>
      _playbackEventController.stream;
  @override
  PlaybackEvent get playbackEvent => PlaybackEvent();

  @override
  int? get currentIndex => _currentIndex;
  @override
  bool get playing => _playing;
  @override
  ProcessingState get processingState => _processingState;
  @override
  LoopMode get loopMode => _loopMode;
  @override
  bool get shuffleModeEnabled => _shuffle;
  @override
  Duration get position => _position;
  @override
  Duration get bufferedPosition => Duration.zero;
  @override
  double get speed => 1.0;
  @override
  final Duration duration;
  @override
  List<IndexedAudioSource> get sequence => _sources;
  @override
  SequenceState get sequenceState => SequenceState(
    sequence: _sources,
    currentIndex: _currentIndex,
    shuffleIndices: const [],
    shuffleModeEnabled: _shuffle,
    loopMode: _loopMode,
  );

  Completer<void>? nextVolumeGate;
  int playCalls = 0;

  @override
  Future<void> setVolume(double volume) async {
    recordedVolumes.add(volume);
    final gate = nextVolumeGate;
    if (gate != null) {
      nextVolumeGate = null;
      await gate.future;
    }
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async {
    _loopMode = mode;
  }

  @override
  Future<void> setShuffleModeEnabled(bool enabled) async {
    _shuffle = enabled;
  }

  @override
  Future<void> setSkipSilenceEnabled(bool enabled) async {}

  @override
  Future<Duration?> setAudioSources(
    List<AudioSource> children, {
    bool preload = true,
    int? initialIndex,
    Duration? initialPosition,
    ShuffleOrder? shuffleOrder,
  }) async {
    _sources = children.whereType<IndexedAudioSource>().toList();
    _currentIndex = initialIndex;
    return duration;
  }

  @override
  Future<void> addAudioSource(AudioSource audioSource) async {
    if (audioSource is IndexedAudioSource) {
      _sources = [..._sources, audioSource];
    }
  }

  @override
  Future<void> insertAudioSource(int index, AudioSource audioSource) async {
    if (audioSource is IndexedAudioSource) {
      final next = List<IndexedAudioSource>.of(_sources);
      next.insert(index.clamp(0, next.length), audioSource);
      _sources = next;
    }
  }

  @override
  Future<void> moveAudioSource(int currentIndex, int newIndex) async {
    if (currentIndex < 0 ||
        currentIndex >= _sources.length ||
        newIndex < 0 ||
        newIndex >= _sources.length) {
      return;
    }
    final next = List<IndexedAudioSource>.of(_sources);
    final moved = next.removeAt(currentIndex);
    next.insert(newIndex, moved);
    _sources = next;
  }

  @override
  Future<void> play() async {
    playCalls++;
    _playing = true;
  }

  @override
  Future<void> pause() async {
    _playing = false;
  }

  @override
  Future<void> stop() async {
    _playing = false;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    hadListenersAtDispose = [
      _indexController.hasListener,
      _positionController.hasListener,
      _playingController.hasListener,
      _processingController.hasListener,
      _playbackEventController.hasListener,
      _durationController.hasListener,
      _loopController.hasListener,
      _shuffleController.hasListener,
    ].any((hasListener) => hasListener);
    await _indexController.close();
    await _playingController.close();
    await _processingController.close();
    await _positionController.close();
    await _durationController.close();
    await _loopController.close();
    await _shuffleController.close();
    await _speedController.close();
    await _sequenceController.close();
    await _playbackEventController.close();
  }

  int disposeCalls = 0;
  bool? hadListenersAtDispose;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PlaybackFaultStorage extends HiveAppStorage {
  _PlaybackFaultStorage(super.box, {required this.interruptWrites});

  final bool interruptWrites;
  final activityIds = <String>[];
  bool _writesInterrupted = false;
  bool _lostAcknowledgement = false;

  @override
  Future<void> setValue(String key, dynamic value) async {
    if (_writesInterrupted ||
        (interruptWrites && key == HiveBox.dailySongPlaysKey)) {
      _writesInterrupted = true;
      throw StateError('Storage interrupted');
    }
    if (key == HiveBox.pendingPlaybackJournalKey && value is Map) {
      activityIds.add(
        value.keys
            .whereType<String>()
            .singleWhere((key) => key.startsWith(HiveBox.playbackReceiptPrefix))
            .substring(HiveBox.playbackReceiptPrefix.length),
      );
    }
    await super.setValue(key, value);
  }

  @override
  Future<void> deleteValue(String key) async {
    if (_writesInterrupted) throw StateError('Storage interrupted');
    await super.deleteValue(key);
    if (!interruptWrites &&
        !_lostAcknowledgement &&
        key == HiveBox.pendingPlaybackJournalKey) {
      _lostAcknowledgement = true;
      throw StateError('Commit acknowledgement lost');
    }
  }
}

class _UnavailableJournalStorage extends FakeAppStorage {
  bool unavailable = true;
  final attemptedIds = <String>{};

  @override
  Future<void> setValue(String key, dynamic value) async {
    if (key == HiveBox.pendingPlaybackJournalKey && value is Map) {
      attemptedIds.add(
        value.keys
            .whereType<String>()
            .singleWhere((key) => key.startsWith(HiveBox.playbackReceiptPrefix))
            .substring(HiveBox.playbackReceiptPrefix.length),
      );
      if (unavailable) throw StateError('Cannot create Hive journal');
    }
    await super.setValue(key, value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => Directory.systemTemp.path,
        );
  });

  group('Saved queue restore', () {
    test('preserves temporarily unplayable entries across saves', () async {
      final storage = FakeAppStorage();
      final repo = SongRepository(
        storage: storage,
        audioQuery: MediaLibrary(),
        playlistDb: PlaylistDB(),
      );
      final first = SongModel({
        '_id': 1,
        'title': 'A',
        '_data': '/a.mp3',
        '_uri': 'file:///a.mp3',
      });
      final unavailable = SongModel({
        '_id': 2,
        'title': 'Missing',
        '_data': '/missing.mp3',
        '_uri': '',
      });
      final last = SongModel({
        '_id': 3,
        'title': 'B',
        '_data': '/b.mp3',
        '_uri': 'file:///b.mp3',
      });
      await storage.setValue(HiveBox.lastPlayedPlaylistKey, [
        first.getMap,
        unavailable.getMap,
        last.getMap,
      ]);

      final stub = _StubAudioPlayer();
      final player = JustAudioPlayer(
        storage: storage,
        songRepository: repo,
        player: stub,
      );
      await player.init();

      expect(player.playlist.map((song) => song.id), [1, 3]);

      final added = SongModel({
        '_id': 4,
        'title': 'C',
        '_data': '/c.mp3',
        '_uri': 'file:///c.mp3',
      });
      await player.addToQueue(added);
      await player.savePlaylist();

      final restored = await player.loadPlaylist();
      expect(restored.map((song) => song.id), [1, 2, 3, 4]);
      await player.dispose();
    });
  });

  group('Transport command races', () {
    test('pause invalidates an in-flight play request', () async {
      final storage = FakeAppStorage();
      final repo = SongRepository(
        storage: storage,
        audioQuery: MediaLibrary(),
        playlistDb: PlaylistDB(),
      );
      final stub = _StubAudioPlayer();
      final player = JustAudioPlayer(
        storage: storage,
        songRepository: repo,
        player: stub,
      );
      await player.init();
      await player.load(const MediaItem(id: '1', title: 'A'), [
        SongModel({
          '_id': 1,
          'title': 'A',
          '_data': '/a.mp3',
          '_uri': 'file:///a.mp3',
        }),
      ], play: false);

      final gate = Completer<void>();
      stub.nextVolumeGate = gate;
      final playFuture = player.play();
      await Future<void>.delayed(Duration.zero);
      await player.pause();
      expect(stub.playing, isFalse);
      expect(stub.recordedVolumes.last, closeTo(1.0, 0.001));

      gate.complete();
      await playFuture;
      expect(stub.playCalls, 0);
      expect(stub.playing, isFalse);
      expect(stub.recordedVolumes.last, closeTo(1.0, 0.001));
      await player.dispose();
    });
  });

  group('Player playback accounting with Hive', () {
    test(
      'shutdown spools activity when Hive never creates the journal',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'playback_spool',
        );
        addTearDown(() => directory.delete(recursive: true));
        final storage = _UnavailableJournalStorage();
        var spoolUnavailable = false;
        PlaybackActivitySpool openSpool() => PlaybackActivitySpool(
          directory: () async {
            if (spoolUnavailable) throw const FileSystemException('No space');
            return directory;
          },
        );
        final spool = openSpool();
        final repo = SongRepository(
          storage: storage,
          audioQuery: MediaLibrary(),
          playlistDb: PlaylistDB(),
          protectedActivityIds: spool.protectedIds,
        );
        var elapsed = Duration.zero;
        final stub = _StubAudioPlayer();
        final player = JustAudioPlayer(
          storage: storage,
          songRepository: repo,
          player: stub,
          activitySpool: spool,
          accountingMonotonicNow: () => elapsed,
        );
        await player.init();
        await player.load(const MediaItem(id: '1', title: 'A'), [
          SongModel({'_id': 1, 'title': 'A', '_uri': 'file:///a.mp3'}),
        ], play: false);
        stub.emitPlayback(playing: true, state: ProcessingState.ready);
        await Future<void>.delayed(Duration.zero);
        elapsed += const Duration(seconds: 4);
        final queueClosed = player.queueStream.drain<void>();
        spoolUnavailable = true;
        await expectLater(player.dispose(), throwsStateError);
        await queueClosed;
        expect(stub.disposeCalls, 1);
        expect(stub.hadListenersAtDispose, isFalse);
        expect(
          storage.getNullable<Object>(HiveBox.pendingPlaybackJournalKey),
          isNull,
        );
        final id = storage.attemptedIds.single;
        spoolUnavailable = false;
        await player.dispose();
        expect(stub.disposeCalls, 1);

        final reopened = openSpool();
        expect(await reopened.protectedIds(), {id});
        initStorage(
          storage: storage,
          playlistDb: PlaylistDB(),
          activitySpool: reopened,
        );
        addTearDown(() => sl.reset());
        await expectLater(recoverStartupStorage(), throwsStateError);
        expect(sl<StorageMutationCoordinator>().isRecoveryBlocked, isTrue);
        expect(await reopened.protectedIds(), {id});
        storage.unavailable = false;
        await recoverStartupStorage();
        expect(sl<StorageMutationCoordinator>().isRecoveryBlocked, isFalse);
        expect(await reopened.protectedIds(), isEmpty);
        expect(storage.attemptedIds, {id});
        expect(
          repo
              .getListeningStats(ListeningStatsPeriod.allTime)
              .listeningDuration,
          const Duration(seconds: 4),
        );
      },
    );

    for (final interrupted in [false, true]) {
      test(
        interrupted
            ? 'startup replays a partially persisted player activity after Hive reopens'
            : 'acknowledgement loss retries the same activity without merging the next play',
        () async {
          final dir = await Directory.systemTemp.createTemp(
            'meloplay_accounting',
          );
          Hive.init(dir.path);
          const boxName = 'playback_activity';
          final coordinator = StorageMutationCoordinator();
          final playlistBox = await Hive.openBox<dynamic>(
            'accounting_playlists',
          );
          final songsBox = await Hive.openBox<dynamic>(
            'accounting_playlist_songs',
          );
          final db = PlaylistDB.forTesting(
            playlistsBox: playlistBox,
            playlistSongsBox: songsBox,
            coordinator: coordinator,
          );
          var box = await Hive.openBox<dynamic>(boxName);
          final storage = _PlaybackFaultStorage(
            box,
            interruptWrites: interrupted,
          );
          final repo = SongRepository(
            storage: storage,
            audioQuery: MediaLibrary(),
            playlistDb: db,
            coordinator: coordinator,
          );
          final calendar = DateTime(2026, 12, 10, 12);
          var elapsed = Duration.zero;
          final stub = _StubAudioPlayer(duration: const Duration(seconds: 8));
          final player = JustAudioPlayer(
            storage: storage,
            songRepository: repo,
            player: stub,
            accountingMonotonicNow: () => elapsed,
            accountingCalendarNow: () => calendar.add(elapsed),
          );
          addTearDown(() async {
            if (box.isOpen) await box.close();
            await playlistBox.close();
            await songsBox.close();
            await dir.delete(recursive: true);
          });
          await player.init();
          await player.load(const MediaItem(id: '1', title: 'A'), [
            SongModel({'_id': 1, 'title': 'A', '_uri': 'file:///a.mp3'}),
          ], play: false);

          Future<void> playSegment() async {
            stub.emitPosition(Duration.zero);
            stub.emitPlayback(playing: true, state: ProcessingState.ready);
            await Future<void>.delayed(Duration.zero);
            elapsed += const Duration(seconds: 2);
            stub.emitPosition(const Duration(seconds: 2));
            await Future<void>.delayed(Duration.zero);
            elapsed += const Duration(seconds: 2);
            stub.emitPlayback(playing: true, state: ProcessingState.completed);
            await Future<void>.delayed(Duration.zero);
            await coordinator.runExclusive(() async {});
            await Future<void>.delayed(Duration.zero);
          }

          await playSegment();
          final submitted = storage.activityIds.single;
          if (interrupted) {
            expect(box.get(HiveBox.pendingPlaybackJournalKey), isNotNull);
            expect(box.get(HiveBox.playCountsKey), {'1': 1});
            expect(box.get(HiveBox.dailySongPlaysKey), isNull);
            await expectLater(player.dispose(), throwsStateError);
            expect(stub.disposeCalls, 1);
            expect(stub.hadListenersAtDispose, isFalse);
            await box.close();
            box = await Hive.openBox<dynamic>(boxName);
            final reopened = HiveAppStorage(box);
            final recoveryCoordinator = StorageMutationCoordinator();
            db.attachCoordinator(recoveryCoordinator);
            final startup = BackupService(
              storage: reopened,
              playlistDb: db,
              coordinator: recoveryCoordinator,
            );
            expect(await startup.recoverPendingRestore(), isTrue);
            expect(await startup.recoverPendingRestore(), isFalse);
            final restarted = SongRepository(
              storage: reopened,
              audioQuery: MediaLibrary(),
              playlistDb: db,
            );
            await restarted.recordQualifiedPlayAndActivity(
              songId: '1',
              activityId: submitted,
              addedSeconds: 4,
              addedPlays: 1,
              now: calendar.add(elapsed),
            );
            expect(restarted.getPlayCount('1'), 1);
            expect(
              restarted.getSongPlayCountsForPeriod(
                ListeningStatsPeriod.day,
                now: calendar,
              ),
              {'1': 1},
            );
            expect(
              restarted
                  .getListeningStats(
                    ListeningStatsPeriod.allTime,
                    now: calendar,
                  )
                  .listeningDuration,
              const Duration(seconds: 4),
            );
          } else {
            await playSegment();
            await player.dispose();
            expect(storage.activityIds, hasLength(2));
            expect(storage.activityIds.last, isNot(submitted));
            expect(repo.getPlayCount('1'), 2);
            expect(
              repo.getSongPlayCountsForPeriod(
                ListeningStatsPeriod.day,
                now: calendar,
              ),
              {'1': 2},
            );
            expect(
              repo
                  .getListeningStats(
                    ListeningStatsPeriod.allTime,
                    now: calendar,
                  )
                  .listeningDuration,
              const Duration(seconds: 8),
            );
          }
        },
      );
    }
  });

  group('ReplayGain transitions (E06)', () {
    test('rapid A->B->C track switch ignores out-of-order stale gain and resets when mode is Off', () async {
      final storage = FakeAppStorage();
      final repo = SongRepository(
        storage: storage,
        audioQuery: MediaLibrary(),
        playlistDb: PlaylistDB(),
      );
      final stub = _StubAudioPlayer();

      final completerA = Completer<ReplayGainTags?>();
      final completerB = Completer<ReplayGainTags?>();
      final completerC = Completer<ReplayGainTags?>();

      final player = JustAudioPlayer(
        storage: storage,
        songRepository: repo,
        player: stub,
        readReplayGain: (path) {
          if (path == '/a.mp3') return completerA.future;
          if (path == '/b.mp3') return completerB.future;
          return completerC.future;
        },
      );

      await player.init();
      await player.setReplayGainMode(ReplayGainMode.track);

      final songs = [
        SongModel({
          '_id': 1,
          'title': 'A',
          'data': '/a.mp3',
          '_uri': 'file:///a.mp3',
        }),
        SongModel({
          '_id': 2,
          'title': 'B',
          'data': '/b.mp3',
          '_uri': 'file:///b.mp3',
        }),
        SongModel({
          '_id': 3,
          'title': 'C',
          'data': '/c.mp3',
          '_uri': 'file:///c.mp3',
        }),
      ];

      await player.load(
        const MediaItem(id: '1', title: 'A'),
        songs,
        play: false,
      );

      // Switch rapidly B -> C before A or B resolves.
      stub.emitIndex(1);
      await Future<void>.delayed(Duration.zero);
      stub.emitIndex(2);
      await Future<void>.delayed(Duration.zero);

      // Stale A and B resolve with heavy attenuation (-12 dB -> ~0.25x).
      completerA.complete(const ReplayGainTags(trackGainDb: -12.0));
      completerB.complete(const ReplayGainTags(trackGainDb: -12.0));
      await Future<void>.delayed(Duration.zero);

      // C resolves with -6 dB (~0.5x).
      completerC.complete(const ReplayGainTags(trackGainDb: -6.0206));
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(stub.recordedVolumes.last, closeTo(0.5, 0.02));

      // Turning ReplayGain Off resets engine volume to 1.0 immediately.
      await player.setReplayGainMode(ReplayGainMode.off);
      expect(stub.recordedVolumes.last, closeTo(1.0, 0.001));

      await player.dispose();
    });
  });
}
