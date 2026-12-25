import 'dart:math' as math;

import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';

/// Read-only embedded lyrics extracted from an audio file container.
class EmbeddedLyrics {
  const EmbeddedLyrics({this.syncedLines = const [], this.plainText});

  final List<LrcLine> syncedLines;
  final String? plainText;

  bool get hasSynced => syncedLines.isNotEmpty;
  bool get hasPlain => plainText != null && plainText!.trim().isNotEmpty;
  bool get isEmpty => !hasSynced && !hasPlain;
}

/// ReplayGain normalization mode.
enum ReplayGainMode { off, track, album }

/// Read-only ReplayGain gain/peak metadata extracted from an audio file.
class ReplayGainTags {
  const ReplayGainTags({
    this.trackGainDb,
    this.trackPeak,
    this.albumGainDb,
    this.albumPeak,
  });

  final double? trackGainDb;
  final double? trackPeak;
  final double? albumGainDb;
  final double? albumPeak;

  bool get isEmpty =>
      trackGainDb == null &&
      trackPeak == null &&
      albumGainDb == null &&
      albumPeak == null;

  /// Computes a safe linear volume scale in `[0.125, 1.0]` for [mode].
  ///
  /// Because `just_audio`'s `AudioPlayer.setVolume` is bounded to `[0.0, 1.0]`,
  /// this implements attenuation-only ReplayGain with peak clipping prevention
  /// (never amplifies above `1.0` and clamps gain to `[-18.0 dB, 0.0 dB]`).
  static double computeScale(ReplayGainTags? tags, ReplayGainMode mode) {
    if (mode == ReplayGainMode.off || tags == null || tags.isEmpty) {
      return 1.0;
    }

    final double? gainDb;
    final double? peak;
    if (mode == ReplayGainMode.album) {
      gainDb = tags.albumGainDb ?? tags.trackGainDb;
      peak = tags.albumPeak ?? tags.trackPeak;
    } else {
      gainDb = tags.trackGainDb ?? tags.albumGainDb;
      peak = tags.trackPeak ?? tags.albumPeak;
    }

    if (gainDb == null || !gainDb.isFinite) return 1.0;

    // Attenuation-only clamp: [-18 dB, 0 dB].
    final clampedDb = gainDb.clamp(-18.0, 0.0);
    var scale = math.pow(10.0, clampedDb / 20.0).toDouble();
    scale = scale.clamp(0.125, 1.0);

    // Prevent clipping if peak metadata is valid and positive. Re-apply after
    // the lower-bound clamp so a malformed peak can never push scale*peak > 1.
    if (peak != null && peak.isFinite && peak > 0.0) {
      final peakCeiling = 1.0 / peak;
      if (peakCeiling < scale) {
        scale = peakCeiling.clamp(0.0001, 1.0);
      }
    }

    return scale;
  }
}

/// Combined read-only embedded metadata (lyrics + ReplayGain) extracted from
/// a bounded prefix of an audio file without modifying the file.
class AudioEmbeddedMetadata {
  const AudioEmbeddedMetadata({this.lyrics, this.replayGain});

  final EmbeddedLyrics? lyrics;
  final ReplayGainTags? replayGain;
}
