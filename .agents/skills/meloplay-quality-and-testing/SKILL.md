---
name: meloplay-quality-and-testing
description: >-
  Guides testing, static analysis, localization hygiene, and documentation hygiene
  for Meloplay. Use when adding tests, fixing lints, updating dependencies, or
  completing a refactor or feature.
---

# Meloplay Quality & Testing

## 1. Static Analysis
- Follow `analysis_options.yaml` (`flutter_lints`) with zero warnings or info-level issues in `lib/` and `test/`.
- Avoid `dynamic` where concrete types are known; prefer `final` locals and `const` constructors.

## 2. Testing Strategy
Mirror `lib/src/` under `test/src/`:
- **Helpers & Routing**: Unit test `LrcParser`, `M3uHelper`, and `AppRouter` argument guards.
- **Repositories & Services**: Unit test sorting, filtering, search, queue logic, and `AppStorage` serialization using mocks/fakes.
- **BLoCs & Cubits**: Test initial state, success transitions, and error/edge-case transitions (`PlayerBloc`, `HomeBloc`, `SearchBloc`, `ThemeBloc`, `LocaleCubit`, `PlaylistsCubit`, `RecentsBloc`, `FavoritesBloc`).
- **Widgets**: Test shared widgets (`MarqueeText`, `ThemedScaffold`, etc.) under Material 3 themes.

## 3. Localization & Docs Hygiene
- When adding UI strings, add keys to all supported locales (`en`, `ru`, `uz`, `es`) in `lib/src/core/l10n/app_localizations.dart` and verify no unintended hardcoded strings remain in `lib/src/`.
- Keep `pubspec.yaml` dependencies minimal and actively used; document any git-pinned packages (e.g., `on_audio_query`) and why.
- Update `README.md` features, dependencies, and setup notes whenever features or packages change.
