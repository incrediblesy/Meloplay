---
name: meloplay-architecture
description: >-
  Enforces consistent feature-first architecture, dependency injection, BLoC/Cubit
  patterns, localization, and type-safe routing in Meloplay. Use when creating,
  refactoring, or reviewing features, BLoCs, repositories, services, or navigation in lib/.
---

# Meloplay Architecture & Consistency

Follow these conventions whenever adding or refactoring code in `lib/src/`.

## 1. Layering & Dependency Injection
- **Constructor injection where practical**: Repositories, services, and BLoCs receive dependencies via constructors, wired in `lib/src/core/di/service_locator.dart`.
- **Single-purpose services**: Keep playback (`MusicPlayer`, `audio_handler.dart`), online lyrics (`OnlineLyricsService`), storage (`AppStorage`, `HiveBox`, `PlaylistDB`), and backup (`BackupService`) isolated from UI concerns.
- **Non-blocking startup**: Never block `main()` on `MusicPlayer.init()`; overlap Hive/PlaylistDB initialization and initialize audio asynchronously in `PlayerBloc` (`PlayerInit`).
- **No UI calls in services/repositories**: Never call `AppSnackBar`, `ScaffoldMessenger`, `Navigator`, or `BuildContext` APIs from services or repositories. Return typed results/failures or emit state so the UI layer handles feedback.

## 2. Feature Folder Structure
Organize each feature under `lib/src/features/<feature>/` (`config`, `home`, `player`, `playlists`, `search`):
```text
<feature>/
├── bloc/           # BLoCs or Cubits + immutable Equatable states
├── data/
│   ├── models/     # Feature-specific models
│   └── repositories/
└── presentation/
    ├── *_page.dart # Full-screen routes
    ├── views/      # Tab or sub-views
    └── widgets/    # Feature-local widgets
```

## 3. State Management (BLoC / Cubit)
- Use `Cubit` for straightforward CRUD or toggle state (e.g., `LocaleCubit`, `EqualizerCubit`, `PermissionCubit`, `PlaylistsCubit`).
- Use `Bloc` when event transformation, debouncing, or multi-stream coordination is needed (e.g., `PlayerBloc`, `HomeBloc`, `SearchBloc`, `ThemeBloc`).
- All states should extend `Equatable` (or use immutable state classes) with explicit loading/loaded/error states where async work happens.

## 4. Localization & Type-Safe Routing
- **Localization**: All user-facing UI strings must go through `AppLocalizations.of(context).tr('<key>')` in `lib/src/core/l10n/app_localizations.dart` (`en`, `ru`, `uz`, `es`), except intentional static credits (`_DeveloperCard` `'Shokh'` / `'Software Engineer'`).
- **Routing**: Define route names and typed argument classes in `lib/src/core/router/app_router.dart`. Guard `settings.arguments` with runtime type checks and return the fallback `Navigation Error` route instead of unsafe `as` casts.

## 5. Verification
- Run `flutter analyze` and `flutter test` after architectural changes to confirm zero analyzer warnings and passing tests.
