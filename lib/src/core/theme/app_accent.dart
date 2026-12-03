import 'package:material_ui/material_ui.dart';

/// Represents a curated Material 3 accent seed color that works across
/// both Light and Dark (including AMOLED True Black) modes.
@immutable
class AppAccent {
  const AppAccent({
    required this.name,
    required this.seedColor,
  });

  final String name;
  final Color seedColor;
}

class AppAccents {
  const AppAccents._();

  static const AppAccent violet = AppAccent(
    name: 'Violet',
    seedColor: Color(0xFF7C3AED),
  );
  static const AppAccent ocean = AppAccent(
    name: 'Ocean',
    seedColor: Color(0xFF0EA5E9),
  );
  static const AppAccent emerald = AppAccent(
    name: 'Emerald',
    seedColor: Color(0xFF10B981),
  );
  static const AppAccent sunset = AppAccent(
    name: 'Sunset',
    seedColor: Color(0xFFF97316),
  );
  static const AppAccent amber = AppAccent(
    name: 'Amber',
    seedColor: Color(0xFFF59E0B),
  );
  static const AppAccent rose = AppAccent(
    name: 'Rose',
    seedColor: Color(0xFFEC4899),
  );
  static const AppAccent crimson = AppAccent(
    name: 'Crimson',
    seedColor: Color(0xFFEF4444),
  );
  static const AppAccent cyan = AppAccent(
    name: 'Cyan',
    seedColor: Color(0xFF06B6D4),
  );
  static const AppAccent indigo = AppAccent(
    name: 'Indigo',
    seedColor: Color(0xFF6366F1),
  );
  static const AppAccent lime = AppAccent(
    name: 'Lime',
    seedColor: Color(0xFF84CC16),
  );
  static const AppAccent monochrome = AppAccent(
    name: 'Monochrome',
    seedColor: Color(0xFF71717A),
  );

  static const List<AppAccent> values = [
    violet,
    ocean,
    emerald,
    sunset,
    amber,
    rose,
    crimson,
    cyan,
    indigo,
    lime,
    monochrome,
  ];

  static AppAccent byName(String name) {
    // Support legacy theme names gracefully
    final normalized = switch (name) {
      'Purple' => violet.name,
      'Blue' => ocean.name,
      'Green' => emerald.name,
      'Orange' => sunset.name,
      'Yellow' => amber.name,
      'Pink' => rose.name,
      'Red' => crimson.name,
      'Teal' => cyan.name,
      'Black' || 'White' || 'Gray' => monochrome.name,
      _ => name,
    };

    return values.firstWhere(
      (accent) => accent.name == normalized,
      orElse: () => violet,
    );
  }
}
