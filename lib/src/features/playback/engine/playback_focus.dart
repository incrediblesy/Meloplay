import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';

/// Translates audio-session events into requests to the playback command owner.
class PlaybackFocus {
  StreamSubscription<void>? _noisy;
  StreamSubscription<AudioInterruptionEvent>? _interruptions;
  bool _resume = false;

  void cancelResume() => _resume = false;

  Future<void> start({
    required bool Function() isPlaying,
    required Future<void> Function() pause,
    required Future<void> Function() pauseForInterruption,
    required Future<void> Function() play,
    required void Function(bool) setDucked,
  }) async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.music());
      _noisy = session.becomingNoisyEventStream.listen((_) {
        cancelResume();
        _request(pause);
      });
      _interruptions = session.interruptionEventStream.listen((event) {
        if (event.type == AudioInterruptionType.duck) {
          setDucked(event.begin);
        } else if (event.begin) {
          _resume = event.type == AudioInterruptionType.pause && isPlaying();
          _request(pauseForInterruption);
        } else if (event.type == AudioInterruptionType.pause && _resume) {
          cancelResume();
          _request(play);
        }
      });
    } catch (error) {
      if (kDebugMode) debugPrint('AudioSession configure skipped: $error');
    }
  }

  void _request(Future<void> Function() command) {
    unawaited(
      Future.sync(command).catchError((Object error) {
        if (kDebugMode) debugPrint('AudioSession command failed: $error');
      }),
    );
  }

  Future<void> dispose() async {
    _resume = false;
    final cancellation = Future.wait<void>([
      if (_noisy != null) _noisy!.cancel(),
      if (_interruptions != null) _interruptions!.cancel(),
    ]);
    _noisy = null;
    _interruptions = null;
    await cancellation;
  }
}
