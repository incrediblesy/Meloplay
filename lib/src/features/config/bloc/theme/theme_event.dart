part of 'theme_bloc.dart';

@immutable
sealed class ThemeEvent {}

final class ChangeThemeMode extends ThemeEvent {
  ChangeThemeMode(this.themeMode);
  final ThemeMode themeMode;
}

final class ChangeAccent extends ThemeEvent {
  ChangeAccent(this.accentName);
  final String accentName;
}

final class ToggleAmoledBlack extends ThemeEvent {
  ToggleAmoledBlack(this.enabled);
  final bool enabled;
}

final class ToggleDynamicColor extends ThemeEvent {
  ToggleDynamicColor(this.enabled);
  final bool enabled;
}

final class ToggleArtworkColor extends ThemeEvent {
  ToggleArtworkColor(this.enabled);
  final bool enabled;
}

final class UpdateArtworkColor extends ThemeEvent {
  UpdateArtworkColor(this.color);
  final Color? color;
}

/// Legacy event kept for backwards compatibility.
final class ChangeTheme extends ThemeEvent {
  ChangeTheme(this.theme);
  final String theme;
}

final class ReloadTheme extends ThemeEvent {}
