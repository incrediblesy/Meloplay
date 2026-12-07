import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/services/audio/music_player.dart';

part 'equalizer_state.dart';

class EqualizerCubit extends Cubit<EqualizerState> {
  EqualizerCubit({required this._musicPlayer, required this._storage})
    : super(const EqualizerState());

  final MusicPlayer _musicPlayer;
  final AppStorage _storage;

  /// Normalized preset curves (-1.0 to 1.0) scaled to device band min/max dB.
  static const Map<String, List<double>> presets = {
    'Flat': [0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass Boost': [0.7, 0.45, 0.0, 0.0, 0.0],
    'Rock': [0.5, 0.25, -0.1, 0.3, 0.55],
    'Pop': [-0.15, 0.3, 0.5, 0.25, -0.15],
    'Jazz': [0.35, 0.15, -0.2, 0.25, 0.4],
    'Classical': [0.45, 0.25, -0.1, 0.2, 0.4],
    'Electronic': [0.6, 0.3, 0.0, 0.35, 0.5],
  };

  Future<void> loadEqualizer() async {
    emit(state.copyWith(status: EqualizerStatus.loading));
    try {
      final params = await _musicPlayer.getEqualizerParameters();
      final preset = _storage.getValue<String>(
        HiveBox.equalizerPresetKey,
        defaultValue: 'Flat',
      );
      final enabled = await _musicPlayer.isEqualizerEnabled();

      if (params == null || params.bands.isEmpty) {
        if (!Platform.isAndroid) {
          emit(
            state.copyWith(
              status: EqualizerStatus.unsupported,
              enabled: false,
              bands: const [],
            ),
          );
          return;
        }

        // On Android, AndroidEqualizer.parameters does not resolve until an
        // audio session is open. Show persisted/default 5-band controls so
        // users can configure EQ before starting playback.
        const defaultFreqs = [60.0, 230.0, 910.0, 3600.0, 14000.0];
        final savedBands = _storage.getNullable<List<dynamic>>(
          HiveBox.equalizerBandsKey,
        );
        final fallbackBands = List<EqualizerBand>.generate(
          defaultFreqs.length,
          (i) {
            final saved = (savedBands != null && i < savedBands.length)
                ? (savedBands[i] as num).toDouble().clamp(-15.0, 15.0)
                : 0.0;
            return EqualizerBand(
              index: i,
              centerFrequencyHz: defaultFreqs[i],
              gain: saved,
              minDecibels: -15.0,
              maxDecibels: 15.0,
            );
          },
        );

        emit(
          state.copyWith(
            status: EqualizerStatus.loaded,
            enabled: enabled,
            bands: fallbackBands,
            selectedPreset: preset,
          ),
        );
        return;
      }

      final bands = params.bands
          .map(
            (band) => EqualizerBand(
              index: band.index,
              centerFrequencyHz: band.centerFrequency,
              gain: band.gain.clamp(params.minDecibels, params.maxDecibels),
              minDecibels: params.minDecibels,
              maxDecibels: params.maxDecibels,
            ),
          )
          .toList();

      emit(
        state.copyWith(
          status: EqualizerStatus.loaded,
          enabled: enabled,
          bands: bands,
          selectedPreset: preset,
        ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: EqualizerStatus.error,
          errorMessage: 'Failed to load equalizer: $e',
        ),
      );
    }
  }

  Future<void> toggleEnabled(bool enabled) async {
    try {
      await _musicPlayer.setEqualizerEnabled(enabled);
      emit(state.copyWith(enabled: enabled));
    } catch (e) {
      emit(
        state.copyWith(
          status: EqualizerStatus.error,
          errorMessage: 'Failed to update equalizer: $e',
        ),
      );
    }
  }

  Future<void> setBandGain(int bandIndex, double gain) async {
    if (bandIndex < 0 || bandIndex >= state.bands.length) return;
    final band = state.bands[bandIndex];
    final clamped = gain.clamp(band.minDecibels, band.maxDecibels);

    final updatedBands = List<EqualizerBand>.from(state.bands);
    updatedBands[bandIndex] = band.copyWith(gain: clamped);

    emit(state.copyWith(bands: updatedBands, selectedPreset: 'Custom'));

    await _storage.setValue(HiveBox.equalizerPresetKey, 'Custom');
    await _musicPlayer.setEqualizerBandLevel(bandIndex, clamped);
  }

  Future<void> applyPreset(String presetName) async {
    final curve = presets[presetName];
    if (curve == null || state.bands.isEmpty) return;

    final updatedBands = <EqualizerBand>[];
    for (var i = 0; i < state.bands.length; i++) {
      final band = state.bands[i];
      final curveIndex = ((i / state.bands.length) * curve.length)
          .floor()
          .clamp(0, curve.length - 1);
      final normalized = curve[curveIndex];
      final gain = normalized >= 0
          ? normalized * band.maxDecibels
          : normalized * band.minDecibels.abs();
      final clamped = gain.clamp(band.minDecibels, band.maxDecibels);

      updatedBands.add(band.copyWith(gain: clamped));
      await _musicPlayer.setEqualizerBandLevel(i, clamped);
    }

    await _storage.setValue(HiveBox.equalizerPresetKey, presetName);
    emit(state.copyWith(bands: updatedBands, selectedPreset: presetName));
  }

  Future<void> reset() async {
    await _musicPlayer.resetEqualizer();
    await _storage.setValue(HiveBox.equalizerPresetKey, 'Flat');
    final resetBands = state.bands.map((b) => b.copyWith(gain: 0.0)).toList();
    emit(state.copyWith(bands: resetBands, selectedPreset: 'Flat'));
  }
}
