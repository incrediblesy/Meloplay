import 'dart:async';

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/core/diagnostics/error_logger.dart';

/// Manages Android hardware equalizer state and Hive persistence for
/// [JustAudioPlayer].
class JustAudioEqualizerController {
  JustAudioEqualizerController({
    required AppStorage storage,
    required AndroidEqualizer equalizer,
  }) : _storage = storage,
       _equalizer = equalizer;

  final AppStorage _storage;
  final AndroidEqualizer _equalizer;

  Future<void> restoreSettings() async {
    if (!Platform.isAndroid) return;
    try {
      final enabled = _storage.getValue<bool>(
        HiveBox.equalizerEnabledKey,
        defaultValue: false,
      );
      await _equalizer.setEnabled(enabled);

      final savedBands = _storage.getNullable<List<dynamic>>(
        HiveBox.equalizerBandsKey,
      );
      if (savedBands != null) {
        final params = await _equalizer.parameters.timeout(
          const Duration(milliseconds: 500),
        );
        for (var i = 0; i < params.bands.length && i < savedBands.length; i++) {
          final gain = (savedBands[i] as num).toDouble();
          await params.bands[i].setGain(gain);
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Equalizer restore skipped: $e');
      }
    }
  }

  Future<bool> isEnabled() async {
    if (!Platform.isAndroid) return false;
    return _storage.getValue<bool>(
      HiveBox.equalizerEnabledKey,
      defaultValue: _equalizer.enabled,
    );
  }

  Future<void> setEnabled(bool enabled) async {
    await _storage.setValue(HiveBox.equalizerEnabledKey, enabled);
    if (Platform.isAndroid) {
      try {
        await _equalizer.setEnabled(enabled);
      } catch (error, stack) {
        unawaited(
          ErrorLogger.instance.recordError(
            error,
            stack,
            context: 'EqualizerSetEnabled',
          ),
        );
      }
    }
  }

  Future<AndroidEqualizerParameters?> getParameters() async {
    if (!Platform.isAndroid) return null;
    try {
      return await _equalizer.parameters.timeout(
        const Duration(milliseconds: 800),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> setBandLevel(int bandIndex, double gain) async {
    if (!Platform.isAndroid) return;
    final stored = _storage.getNullable<List<dynamic>>(
      HiveBox.equalizerBandsKey,
    );
    final levels = stored != null
        ? stored.map((e) => (e as num).toDouble()).toList()
        : List<double>.filled(5, 0.0, growable: true);
    while (levels.length <= bandIndex) {
      levels.add(0.0);
    }
    levels[bandIndex] = gain;
    await _storage.setValue(HiveBox.equalizerBandsKey, levels);

    try {
      final params = await _equalizer.parameters.timeout(
        const Duration(milliseconds: 500),
      );
      if (bandIndex >= 0 && bandIndex < params.bands.length) {
        await params.bands[bandIndex].setGain(gain);
      }
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'EqualizerSetBand',
        ),
      );
    }
  }

  Future<void> reset() async {
    if (!Platform.isAndroid) return;
    await _storage.setValue(
      HiveBox.equalizerBandsKey,
      List<double>.filled(5, 0.0),
    );
    try {
      final params = await _equalizer.parameters.timeout(
        const Duration(milliseconds: 500),
      );
      for (final band in params.bands) {
        await band.setGain(0.0);
      }
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'EqualizerReset',
        ),
      );
    }
  }
}
