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
- **Single-purpose services & command ownership**: Keep playback (`MusicPlayer`, `JustAudioPlayer`, `MeloplayAudioHandler` delegating commands to `JustAudioPlayer`), online lyrics (`OnlineLyricsService`), updates (`UpdateCheckService`), diagnostics (`ErrorLogger`), storage (`AppStorage`, `HiveBox`, `PlaylistDB`), and backup (`BackupService`) isolated from UI concerns.
- **Non-blocking startup**: Never block `main()` on `MusicPlayer.init()`; overlap Hive/PlaylistDB initialization and initialize audio asynchronously in `PlayerBloc` (`PlayerInit`).
- **No UI calls in services/repositories**: Never call `AppSnackBar`, `ScaffoldMessenger`, `Navigator`, or `BuildContext` APIs from services or repositories. Return typed results/failures (`TagUpdateResult`, `BackupRestorePreview`, `BackupRestoreSummary`) or emit state so the UI layer handles feedback.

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
- Use `Cubit` for straightforward CRUD or toggle state (`LocaleCubit`, `EqualizerCubit`, `PermissionCubit`, `PlaylistsCubit`).
- Use `Bloc` when event transformation, debouncing, latest-query-wins cancellation, or multi-stream coordination is needed (`PlayerBloc`, `HomeBloc`, `SearchBloc`, `ThemeBloc`).
- All states should be immutable with explicit loading/loaded/error states and query/generation identity where async races can occur.

## 4. Localization & Type-Safe Routing
- **Localization**: All user-facing UI strings must go through `AppLocalizations.of(context).tr('<key>')` with keys in `lib/src/core/l10n/translations/{en,ru,uz,es}.dart`, except static developer credits (`DeveloperCard` `'Shokh'` / `'Software Engineer'`).
- **Routing**: Define route names and typed argument classes in `lib/src/core/router/app_router.dart`. Guard `settings.arguments` with runtime type checks and return the fallback `Navigation Error` route instead of unsafe `as` casts.

## 5. Verification
- Run `flutter analyze --fatal-infos` and `flutter test` after architectural changes to confirm zero analyzer issues and passing tests.
