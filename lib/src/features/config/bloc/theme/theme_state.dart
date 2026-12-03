part of 'theme_bloc.dart';

class ThemeState extends Equatable {
  const ThemeState({
    required this.accentName,
    this.themeMode = ThemeMode.system,
    this.amoledBlack = false,
    this.useDynamicColor = false,
    this.useArtworkColor = false,
    this.artworkSeedColor,
  });

  final String accentName;
  final ThemeMode themeMode;
  final bool amoledBlack;
  final bool useDynamicColor;
  final bool useArtworkColor;
  final Color? artworkSeedColor;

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
  ];
}
