import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show LoopMode, ProcessingState;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/shared/presentation/sheets/up_next_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class _StubPlayer implements MusicPlayer {
  _StubPlayer(this._queue, this._index);

  final List<SongModel> _queue;
  final int _index;

  final _playingCtrl = StreamController<bool>.broadcast();
  final _posCtrl = StreamController<Duration>.broadcast();
  final _durCtrl = StreamController<Duration?>.broadcast();
  final _idxCtrl = StreamController<int?>.broadcast();
  final _queueCtrl = StreamController<List<SongModel>>.broadcast();
  final _shuffleCtrl = StreamController<bool>.broadcast();
  final _loopCtrl = StreamController<LoopMode>.broadcast();
  final _speedCtrl = StreamController<double>.broadcast();
  final _processingCtrl = StreamController<ProcessingState>.broadcast();

  @override
  List<SongModel> get queue => _queue;
  @override
  int? get currentSongIndex => _index;
  @override
  MediaItem? get currentMediaItem => _index >= 0 && _index < _queue.length
      ? _queue[_index].toMediaItem()
      : null;
  @override
  bool get isPlaying => false;
  @override
  Duration get currentPosition => Duration.zero;
  @override
  Duration get currentDuration => const Duration(minutes: 3);
  @override
  bool get isShuffleEnabled => false;
  @override
  bool isSkipSilenceEnabled() => false;
  @override
  LoopMode get currentLoopMode => LoopMode.off;

  @override
  Stream<bool> get playing => _playingCtrl.stream;
  @override
  Stream<Duration> get position => _posCtrl.stream;
  @override
  Stream<Duration?> get duration => _durCtrl.stream;
  @override
  Stream<int?> get currentIndex => _idxCtrl.stream;
  @override
  Stream<List<SongModel>> get queueStream => _queueCtrl.stream;
  @override
  Stream<bool> get shuffleModeEnabled => _shuffleCtrl.stream;
  @override
  Stream<LoopMode> get loopMode => _loopCtrl.stream;
  @override
  Stream<double> get speedStream => _speedCtrl.stream;
  @override
  Stream<ProcessingState> get processingStateStream => _processingCtrl.stream;

  @override
  MediaItem getMediaItemFromSong(SongModel song) => song.toMediaItem();

  @override
  Future<void> init() async {}
  @override
  Future<void> dispose() async {
    await _playingCtrl.close();
    await _processingCtrl.close();
    await _posCtrl.close();
    await _durCtrl.close();
    await _idxCtrl.close();
    await _queueCtrl.close();
    await _shuffleCtrl.close();
    await _loopCtrl.close();
    await _speedCtrl.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('UpNextSheet scrolls to the currently playing track on open', (
    tester,
  ) async {
    final queue = List<SongModel>.generate(
      40,
      (i) => SongModel({
        '_id': i + 1,
        'title': 'Queue Track ${i + 1}',
        'artist': 'Artist ${i + 1}',
        '_data': '/storage/emulated/0/Music/track_${i + 1}.mp3',
        'duration': 180000,
      }),
    );
    const activeIndex = 28;
    final stub = _StubPlayer(queue, activeIndex);
    final bloc = PlayerBloc(stub)..add(PlayerInit());
    addTearDown(() async {
      await bloc.close();
      await stub.dispose();
    });

    await tester.pumpWidget(
      BlocProvider<PlayerBloc>.value(
        value: bloc,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showUpNextSheet(context),
                child: const Text('Open Queue'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Queue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    // Active track (29) should be scrolled into view, while track 1 is off-screen.
    expect(find.text('Queue Track 29'), findsOneWidget);
    expect(find.text('Queue Track 1'), findsNothing);
  });

  testWidgets(
    'UpNextSheet handles duplicate song IDs without duplicate key crash',
    (tester) async {
      final dupSong = SongModel({
        '_id': 42,
        'title': 'Repeated Song',
        'artist': 'Artist',
        '_data': '/storage/emulated/0/Music/repeated.mp3',
        'duration': 180000,
      });
      final queue = [dupSong, dupSong];
      final stub = _StubPlayer(queue, 0);
      final bloc = PlayerBloc(stub)..add(PlayerInit());
      addTearDown(() async {
        await bloc.close();
        await stub.dispose();
      });

      await tester.pumpWidget(
        BlocProvider<PlayerBloc>.value(
          value: bloc,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showUpNextSheet(context),
                  child: const Text('Open Queue'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Queue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Repeated Song'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
}
