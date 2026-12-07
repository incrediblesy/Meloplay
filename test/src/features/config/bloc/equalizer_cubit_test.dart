import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/services/audio/music_player.dart';
import 'package:meloplay/src/features/config/bloc/equalizer/equalizer_cubit.dart';

import '../../../../helpers/fake_storage.dart';

class _FakeMusicPlayer implements MusicPlayer {
  bool eqEnabled = false;
  AndroidEqualizerParameters? eqParams;
  final Map<int, double> bandLevels = {};
  bool resetCalled = false;

  @override
  Future<bool> isEqualizerEnabled() async => eqEnabled;

  @override
  Future<void> setEqualizerEnabled(bool enabled) async {
    eqEnabled = enabled;
  }

  @override
  Future<AndroidEqualizerParameters?> getEqualizerParameters() async => eqParams;

  @override
  Future<void> setEqualizerBandLevel(int bandIndex, double gain) async {
    bandLevels[bandIndex] = gain;
  }

  @override
  Future<void> resetEqualizer() async {
    resetCalled = true;
    bandLevels.clear();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('EqualizerCubit', () {
    late _FakeMusicPlayer musicPlayer;
    late FakeAppStorage storage;
    late EqualizerCubit cubit;

    setUp(() {
      musicPlayer = _FakeMusicPlayer();
      storage = FakeAppStorage();
      cubit = EqualizerCubit(musicPlayer: musicPlayer, storage: storage);
    });

    tearDown(() async {
      await cubit.close();
    });

    test('emits unsupported when equalizer parameters are null', () async {
      await cubit.loadEqualizer();
      expect(cubit.state.status, EqualizerStatus.unsupported);
    });

    test('toggleEnabled updates state and delegates to MusicPlayer', () async {
      await cubit.toggleEnabled(true);
      expect(cubit.state.enabled, isTrue);
      expect(musicPlayer.eqEnabled, isTrue);
    });

    test('reset delegates to MusicPlayer and resets preset to Flat', () async {
      await cubit.reset();
      expect(musicPlayer.resetCalled, isTrue);
      expect(cubit.state.selectedPreset, 'Flat');
    });
  });
}
