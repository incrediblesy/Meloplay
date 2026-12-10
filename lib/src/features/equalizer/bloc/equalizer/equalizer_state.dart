part of 'equalizer_cubit.dart';

enum EqualizerStatus { initial, loading, loaded, unsupported, error }

class EqualizerBand extends Equatable {
  const EqualizerBand({
    required this.index,
    required this.centerFrequencyHz,
    required this.gain,
    required this.minDecibels,
    required this.maxDecibels,
  });

  final int index;
  final double centerFrequencyHz;
  final double gain;
  final double minDecibels;
  final double maxDecibels;

  EqualizerBand copyWith({double? gain}) {
    return EqualizerBand(
      index: index,
      centerFrequencyHz: centerFrequencyHz,
      gain: gain ?? this.gain,
      minDecibels: minDecibels,
      maxDecibels: maxDecibels,
    );
  }

  @override
  List<Object?> get props => [
    index,
    centerFrequencyHz,
    gain,
    minDecibels,
    maxDecibels,
  ];
}

class EqualizerState extends Equatable {
  const EqualizerState({
    this.status = EqualizerStatus.initial,
    this.enabled = false,
    this.bands = const [],
    this.selectedPreset = 'Flat',
    this.customPresets = const {},
    this.errorMessage,
  });

  final EqualizerStatus status;
  final bool enabled;
  final List<EqualizerBand> bands;
  final String selectedPreset;
  final Map<String, List<double>> customPresets;
  final String? errorMessage;

  EqualizerState copyWith({
    EqualizerStatus? status,
    bool? enabled,
    List<EqualizerBand>? bands,
    String? selectedPreset,
    Map<String, List<double>>? customPresets,
    String? errorMessage,
  }) {
    return EqualizerState(
      status: status ?? this.status,
      enabled: enabled ?? this.enabled,
      bands: bands ?? this.bands,
      selectedPreset: selectedPreset ?? this.selectedPreset,
      customPresets: customPresets ?? this.customPresets,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    enabled,
    bands,
    selectedPreset,
    customPresets,
    errorMessage,
  ];
}
