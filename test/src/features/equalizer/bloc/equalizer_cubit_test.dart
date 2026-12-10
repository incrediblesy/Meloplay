import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/features/playback/engine/music_player.dart';
import 'package:meloplay/src/features/equalizer/bloc/equalizer/equalizer_cubit.dart';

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
  Future<AndroidEqualizerParameters?> getEqualizerParameters() async =>
      eqParams;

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

    test('saveCustomPreset rejects built-in names and empty names', () async {
      expect(await cubit.saveCustomPreset('   '), isFalse);
      expect(await cubit.saveCustomPreset('Flat'), isFalse);
      expect(await cubit.saveCustomPreset('Custom'), isFalse);
    });

    test('saveCustomPreset persists and deleteCustomPreset removes', () async {
      cubit.emit(
        const EqualizerState(
          status: EqualizerStatus.loaded,
          enabled: true,
          bands: [
            EqualizerBand(
              index: 0,
              centerFrequencyHz: 60,
              gain: 4.5,
              minDecibels: -15,
              maxDecibels: 15,
            ),
          ],
        ),
      );

      expect(await cubit.saveCustomPreset('Headphones'), isTrue);
      expect(cubit.state.selectedPreset, 'Headphones');
      expect(cubit.state.customPresets['Headphones'], [4.5]);

      await cubit.applyPreset('Flat');
      expect(cubit.state.bands.first.gain, 0.0);

      await cubit.applyPreset('Headphones');
      expect(cubit.state.bands.first.gain, 4.5);

      await cubit.deleteCustomPreset('Headphones');
      expect(cubit.state.customPresets.containsKey('Headphones'), isFalse);
      expect(cubit.state.selectedPreset, 'Custom');
    });
  });
}
