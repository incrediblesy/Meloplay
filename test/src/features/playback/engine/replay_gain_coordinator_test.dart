import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:meloplay/src/features/metadata/data/metadata_models.dart';
import 'package:meloplay/src/features/playback/engine/replay_gain_coordinator.dart';

void main() {
  test(
    'stale track metadata cannot overwrite the current track scale',
    () async {
      final oldRead = Completer<ReplayGainTags?>();
      final currentRead = Completer<ReplayGainTags?>();
      var track = (id: 1, path: 'old-track.mp3');
      final reads = <String, Completer<ReplayGainTags?>>{
        track.path: oldRead,
        'current-track.mp3': currentRead,
      };
      late final ReplayGainCoordinator coordinator;
      var appliedScale = 1.0;
      coordinator = ReplayGainCoordinator(
        readTags: (path) => reads[path]!.future,
        currentTrack: () => track,
        onScaleChanged: () => appliedScale = coordinator.scale,
      );

      coordinator.setMode(ReplayGainMode.track);
      track = (id: 2, path: 'current-track.mp3');
      coordinator.refresh();

      currentRead.complete(const ReplayGainTags(trackGainDb: -6));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      final currentScale = ReplayGainTags.computeScale(
        const ReplayGainTags(trackGainDb: -6),
        ReplayGainMode.track,
      );
      expect(coordinator.scale, currentScale);

      oldRead.complete(const ReplayGainTags(trackGainDb: -18));
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(coordinator.scale, currentScale);
      expect(appliedScale, currentScale);
    },
  );

  test('ReplayGain peak protection holds even for malformed peak values', () {
    final scale = ReplayGainTags.computeScale(
      const ReplayGainTags(trackGainDb: 0, trackPeak: 10),
      ReplayGainMode.track,
    );
    expect(scale * 10, lessThanOrEqualTo(1.0));
  });

  test(
    'turning ReplayGain off resets scale and invalidates pending reads',
    () async {
      final firstRead = Completer<ReplayGainTags?>();
      final staleRead = Completer<ReplayGainTags?>();
      var readCount = 0;
      var track = (id: 1, path: 'track.mp3');
      late final ReplayGainCoordinator coordinator;
      var appliedScale = 1.0;
      coordinator = ReplayGainCoordinator(
        readTags: (_) => readCount++ == 0 ? firstRead.future : staleRead.future,
        currentTrack: () => track,
        onScaleChanged: () => appliedScale = coordinator.scale,
      );

      coordinator.setMode(ReplayGainMode.track);
      firstRead.complete(const ReplayGainTags(trackGainDb: -12));
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(coordinator.scale, lessThan(1));

      track = (id: 2, path: 'other.mp3');
      coordinator.refresh();
      coordinator.setMode(ReplayGainMode.off);
      staleRead.complete(const ReplayGainTags(trackGainDb: -18));
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(coordinator.scale, 1);
      expect(appliedScale, 1);
      expect(coordinator.mode, ReplayGainMode.off);
    },
  );
}
