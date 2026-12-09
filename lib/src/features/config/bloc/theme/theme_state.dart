part of 'theme_bloc.dart';

enum PlayerStyle { classic, immersive, vinyl }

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
    this.playerStyle = PlayerStyle.classic,
    this.floatingMiniPlayer = false,
    this.startupDestination = 'library',
    this.compactDensity = false,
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
  final PlayerStyle playerStyle;
  final bool floatingMiniPlayer;
  final String startupDestination;
  final bool compactDensity;
  final bool reducedMotion;

  /// Backwards-compatible alias for [accentName].
  String get theme => accentName;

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
    PlayerStyle? playerStyle,
    bool? floatingMiniPlayer,
    String? startupDestination,
    bool? compactDensity,
    bool? reducedMotion,
  }) {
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
      playerStyle: playerStyle ?? this.playerStyle,
      floatingMiniPlayer: floatingMiniPlayer ?? this.floatingMiniPlayer,
      startupDestination: startupDestination ?? this.startupDestination,
      compactDensity: compactDensity ?? this.compactDensity,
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
    playerStyle,
    floatingMiniPlayer,
    startupDestination,
    compactDensity,
    reducedMotion,
  ];
}
