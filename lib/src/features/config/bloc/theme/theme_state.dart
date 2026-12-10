part of 'theme_bloc.dart';

enum PlayerStyle { classic, immersive, minimal, vinyl }

enum DensityLevel { compact, comfortable, spacious }

enum VisualStylePreset {
  amoledMinimal,
  artworkImmersive,
  materialExpressive,
  editorial,
}

class ThemeState extends Equatable {
  const ThemeState({
    required this.accentName,
    this.themeMode = ThemeMode.system,
    this.amoledBlack = false,
    this.useDynamicColor = false,
    this.useArtworkColor = false,
    this.artworkSeedColor,
    this.customSeedColorValue,
    this.playerBackgroundSolid = false,
    this.playerBackgroundIntensity = 0.7,
    this.playerStyle = PlayerStyle.classic,
    this.floatingMiniPlayer = false,
    this.showMiniPlayerQueue = true,
    this.startupDestination = 'library',
    this.densityLevel = DensityLevel.comfortable,
    this.reducedMotion = false,
  });

  final String accentName;
  final ThemeMode themeMode;
  final bool amoledBlack;
  final bool useDynamicColor;
  final bool useArtworkColor;
  final Color? artworkSeedColor;
  final int? customSeedColorValue;
  final bool playerBackgroundSolid;
  final double playerBackgroundIntensity;
  final PlayerStyle playerStyle;
  final bool floatingMiniPlayer;
  final bool showMiniPlayerQueue;
  final String startupDestination;
  final DensityLevel densityLevel;
  final bool reducedMotion;

  /// Backwards-compatible alias for [accentName].
  String get theme => accentName;

  /// Backwards-compatible getter derived from [densityLevel].
  bool get compactDensity => densityLevel == DensityLevel.compact;

  ThemeState copyWith({
    String? accentName,
    ThemeMode? themeMode,
    bool? amoledBlack,
    bool? useDynamicColor,
    bool? useArtworkColor,
    Color? artworkSeedColor,
    bool clearArtworkSeedColor = false,
    int? customSeedColorValue,
    bool clearCustomSeedColor = false,
    bool? playerBackgroundSolid,
    double? playerBackgroundIntensity,
    PlayerStyle? playerStyle,
    bool? floatingMiniPlayer,
    bool? showMiniPlayerQueue,
    String? startupDestination,
    DensityLevel? densityLevel,
    bool? compactDensity,
    bool? reducedMotion,
  }) {
    final resolvedDensity =
        densityLevel ??
        (compactDensity != null
            ? (compactDensity ? DensityLevel.compact : DensityLevel.comfortable)
            : this.densityLevel);
    return ThemeState(
      accentName: accentName ?? this.accentName,
      themeMode: themeMode ?? this.themeMode,
      amoledBlack: amoledBlack ?? this.amoledBlack,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      useArtworkColor: useArtworkColor ?? this.useArtworkColor,
      artworkSeedColor: clearArtworkSeedColor
          ? null
          : (artworkSeedColor ?? this.artworkSeedColor),
      customSeedColorValue: clearCustomSeedColor
          ? null
          : (customSeedColorValue ?? this.customSeedColorValue),
      playerBackgroundSolid:
          playerBackgroundSolid ?? this.playerBackgroundSolid,
      playerBackgroundIntensity:
          playerBackgroundIntensity ?? this.playerBackgroundIntensity,
      playerStyle: playerStyle ?? this.playerStyle,
      floatingMiniPlayer: floatingMiniPlayer ?? this.floatingMiniPlayer,
      showMiniPlayerQueue: showMiniPlayerQueue ?? this.showMiniPlayerQueue,
      startupDestination: startupDestination ?? this.startupDestination,
      densityLevel: resolvedDensity,
      reducedMotion: reducedMotion ?? this.reducedMotion,
    );
  }

  @override
  List<Object?> get props => [
    accentName,
    themeMode,
    amoledBlack,
    useDynamicColor,
    useArtworkColor,
    artworkSeedColor,
    customSeedColorValue,
    playerBackgroundSolid,
    playerBackgroundIntensity,
    playerStyle,
    floatingMiniPlayer,
    showMiniPlayerQueue,
    startupDestination,
    densityLevel,
    reducedMotion,
  ];
}
