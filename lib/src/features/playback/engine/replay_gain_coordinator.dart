import 'dart:async';

import 'package:meloplay/src/core/diagnostics/error_logger.dart';
import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/features/metadata/data/metadata_models.dart';
import 'package:meloplay/src/features/playback/engine/replay_gain_metadata_cache.dart';

typedef ReplayGainTrack = ({int id, String path});

/// Resolves current-track ReplayGain metadata while rejecting stale lookups.
///
/// The caller remains responsible for combining [scale] with user volume,
/// ducking, fades, and the audio engine's volume command.
class ReplayGainCoordinator {
  ReplayGainCoordinator({
    required Future<ReplayGainTags?> Function(String path) readTags,
    required ReplayGainTrack? Function() currentTrack,
    required void Function() onScaleChanged,
    ReplayGainMetadataCache? cache,
  }) : _readTags = readTags,
       _currentTrack = currentTrack,
       _onScaleChanged = onScaleChanged,
       _cache = cache ?? ReplayGainMetadataCache();

  final Future<ReplayGainTags?> Function(String path) _readTags;
  final ReplayGainTrack? Function() _currentTrack;
  final void Function() _onScaleChanged;
  final ReplayGainMetadataCache _cache;

  ReplayGainMode _mode = ReplayGainMode.off;
  double _scale = 1;
  int _epoch = 0;

  ReplayGainMode get mode => _mode;
  double get scale => _scale;

  void setMode(ReplayGainMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    refresh();
  }

  void invalidate([String? filePath]) => _cache.invalidate(filePath);

  /// Invalidates pending lookups and resets attenuation, e.g. when queue clears.
  void reset() {
    _epoch++;
    _scale = 1;
  }

  void refresh() {
    final epoch = ++_epoch;
    final mode = _mode;
    if (mode == ReplayGainMode.off) {
      _setScale(1);
      return;
    }

    final track = _currentTrack();
    if (track == null) {
      _setScale(1);
      return;
    }

    // Keep an old track's attenuation from leaking while resolving new tags.
    _setScale(1);
    unawaited(_resolve(track, mode, epoch));
  }

  Future<void> _resolve(
    ReplayGainTrack track,
    ReplayGainMode mode,
    int epoch,
  ) async {
    try {
      final cacheKey = await _cache.keyForPath(track.path);
      if (epoch != _epoch) return;

      final cached = _cache.get(cacheKey);
      final ReplayGainTags? tags;
      if (cached.found) {
        tags = cached.tags;
      } else {
        tags = await _readTags(track.path);
        if (epoch != _epoch) return;
        _cache.put(cacheKey, tags);
      }

      final current = _currentTrack();
      if (epoch != _epoch ||
          current?.id != track.id ||
          current?.path != track.path) {
        return;
      }
      _setScale(ReplayGainTags.computeScale(tags, mode));
    } catch (error, stack) {
      unawaited(
        ErrorLogger.instance.recordError(
          error,
          stack,
          context: 'ReplayGainResolve',
        ),
      );
    }
  }

  void _setScale(double value) {
    if ((value - _scale).abs() <= 0.001) return;
    _scale = value;
    _onScaleChanged();
  }
}
