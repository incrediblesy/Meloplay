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
- **Constructor injection where practical**: Repositories, services, and BLoCs receive dependencies via constructors, wired in `lib/src/app/di/service_locator.dart`.
- **Single-purpose services & command ownership**: Keep playback (`MusicPlayer`, `JustAudioPlayer`, `MeloplayAudioHandler` delegating commands to `JustAudioPlayer`) under `features/playback/engine`; lyrics under `features/lyrics/data`; updates in `core/updates`; diagnostics in `core/diagnostics`; shared persistence primitives in `core/storage`; playlists in `features/playlists/data`; and backup in `features/backup/data`.
- **Non-blocking startup**: Never block `main()` on `MusicPlayer.init()`; overlap Hive/PlaylistDB initialization and initialize audio asynchronously in `PlayerBloc` (`PlayerInit`).
- **No UI calls in services/repositories**: Never call `AppSnackBar`, `ScaffoldMessenger`, `Navigator`, or `BuildContext` APIs from services or repositories. Return typed results/failures (`TagUpdateResult`, `BackupRestorePreview`, `BackupRestoreSummary`) or emit state so the UI layer handles feedback.

## 2. Feature Folder Structure
Organize behavior under its current owner in `lib/src/features/`: `home`, `library`, `playback`, `playlists`, `listening_history`, `lyrics`, `metadata`, `appearance`, `equalizer`, `backup`, `settings`, or `search`. Keep app composition in `lib/src/app/` and infrastructure-only code in `lib/src/core/`.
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
- Use `Bloc` when event transformation, debouncing, latest-query-wins cancellation, or multi-stream coordination is needed (`PlayerBloc`, `LibraryBloc`, `SearchBloc`, `ThemeBloc`).
- All states should be immutable with explicit loading/loaded/error states and query/generation identity where async races can occur.

## 4. Localization & Type-Safe Routing
- **Localization**: All user-facing UI strings must go through `AppLocalizations.of(context).tr('<key>')` with keys in `lib/src/core/l10n/translations/{en,ru,uz,es}.dart`, except static developer credits (`DeveloperCard` `'Shokh'` / `'Software Engineer'`).
- **Routing**: Define route names and typed argument classes in `lib/src/app/navigation/app_router.dart`. Guard `settings.arguments` with runtime type checks and return the fallback `Navigation Error` route instead of unsafe `as` casts.

## 5. Verification
- Run `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze --fatal-infos`, and affected architecture/feature tests. Follow the full gate in `AGENTS.md` before handoff.
