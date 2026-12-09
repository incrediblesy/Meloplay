import 'dart:async';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/helpers/audio_metadata_reader.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/services/audio/just_audio_player.dart';
import 'package:meloplay/src/core/services/storage/playlist_db.dart';
import 'package:meloplay/src/features/playlists/data/repositories/song_repository.dart';

import '../../../helpers/fake_storage.dart';

class _StubAudioPlayer implements AudioPlayer {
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
  final ProcessingState _processingState = ProcessingState.ready;
  LoopMode _loopMode = LoopMode.off;
  bool _shuffle = false;
  final Duration _position = Duration.zero;
  List<IndexedAudioSource> _sources = const [];

  void emitIndex(int? index) {
    _currentIndex = index;
    _indexController.add(index);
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
  Duration? get duration => const Duration(minutes: 3);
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

  @override
  Future<void> setVolume(double volume) async {
    recordedVolumes.add(volume);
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
    return const Duration(minutes: 3);
  }

  @override
  Future<void> play() async {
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

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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
