---
name: meloplay-quality-and-testing
description: >-
  Guides testing, static analysis, localization hygiene, and documentation hygiene
  for Meloplay. Use when adding tests, fixing lints, updating dependencies, or
  completing a refactor or feature.
---

# Meloplay Quality & Testing

## 1. Static Analysis
- Follow the tightened `analysis_options.yaml` (`strict-casts`, `strict-inference`, `strict-raw-types`, `flutter_lints` + `always_declare_return_types`, `avoid_dynamic_calls`, `cancel_subscriptions`, `close_sinks`, `prefer_const_constructors`, `prefer_const_declarations`, `prefer_final_locals`, `prefer_single_quotes`, `unawaited_futures`, `use_super_parameters`) with zero warnings or info-level issues under `flutter analyze --fatal-infos` in `lib/` and `test/`.
- Avoid `dynamic` where concrete types are known; prefer `final` locals and `const` constructors.
- For cutting releases, follow the `meloplay-release` skill (SemVer + Conventional Commits + annotated tag).

## 2. Testing Strategy
Mirror `lib/src/` under `test/src/`:
- **Helpers & Routing**: Unit test `LrcParser`, `M3uHelper`, `OnlineLyricsService` (loopback `HttpServer`), and `AppRouter` argument guards.
- **Repositories, Services & Performance**: Unit test sorting, filtering, search, queue logic, `SongRepository` (favorites/recents/most-played), `BackupService`, `AppStorage` serialization, and large-library performance budgets (`performance_and_edge_cases_test.dart`).
- **BLoCs & Cubits**: Test initial state, success transitions, and error/edge-case transitions (`PlayerBloc`, `HomeBloc`, `SearchBloc`, `ThemeBloc`, `LocaleCubit`, `PlaylistsCubit`, `RecentsBloc`, `FavoritesBloc`, `EqualizerCubit`).
- **Architecture & Parity Guardrails**: Maintain UI/layer boundaries (`architecture_guardrails_test.dart`), `HiveBox.backupPreferenceKeys` parity (`backup_service_test.dart`), `ErrorLogger` coverage (`error_logger_test.dart`), and exact 4-locale key parity (`en`, `ru`, `uz`, `es`) in `app_localizations_test.dart` / `locale_cubit_test.dart`.
- **Widgets**: Test shared widgets and pages (`MarqueeText`, `ThemedScaffold`, `MostPlayedPage`) under Material 3 themes.

## 3. Localization & Docs Hygiene
- When adding UI strings, add keys to all supported locales in `lib/src/core/l10n/translations/{en,ru,uz,es}.dart`; `app_localizations_test.dart` automatically enforces key parity, `{placeholder}` parity, valid `tr()` keys, and zero hardcoded UI strings in `lib/`.
- Keep `pubspec.yaml` dependencies minimal and actively used; prefer lightweight in-house platform channels (such as `MediaLibraryPlugin.kt` and `MeloplayAppWidgetProvider.kt`) over unmaintained third-party plugins.
- Update `README.md` features, dependencies, and setup notes whenever features or packages change.
