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

final class SetCustomSeedColor extends ThemeEvent {
  SetCustomSeedColor(this.colorValue);
  final int? colorValue;
}

final class TogglePlayerBackgroundSolid extends ThemeEvent {
  TogglePlayerBackgroundSolid(this.enabled);
  final bool enabled;
}

final class ToggleCompactDensity extends ThemeEvent {
  ToggleCompactDensity(this.enabled);
  final bool enabled;
}

final class ChangeDensityLevel extends ThemeEvent {
  ChangeDensityLevel(this.level);
  final DensityLevel level;
}

final class ChangePlayerBackgroundIntensity extends ThemeEvent {
  ChangePlayerBackgroundIntensity(this.intensity);
  final double intensity;
}

final class ApplyVisualStylePreset extends ThemeEvent {
  ApplyVisualStylePreset(this.preset);
  final VisualStylePreset preset;
}

final class ResetAppearanceDefaults extends ThemeEvent {}

final class ToggleReducedMotion extends ThemeEvent {
  ToggleReducedMotion(this.enabled);
  final bool enabled;
}

final class ChangePlayerStyle extends ThemeEvent {
  ChangePlayerStyle(this.style);
  final PlayerStyle style;
}

final class ToggleFloatingMiniPlayer extends ThemeEvent {
  ToggleFloatingMiniPlayer(this.enabled);
  final bool enabled;
}

final class ToggleMiniPlayerQueue extends ThemeEvent {
  ToggleMiniPlayerQueue(this.enabled);
  final bool enabled;
}

final class ChangeStartupDestination extends ThemeEvent {
  ChangeStartupDestination(this.destination);
  final String destination;
}

/// Legacy event kept for backwards compatibility.
final class ChangeTheme extends ThemeEvent {
  ChangeTheme(this.theme);
  final String theme;
}

final class ReloadTheme extends ThemeEvent {}
