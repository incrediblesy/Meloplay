# Meloplay Core Rules

## 1. Engineering Principles
- Follow **DRY**, **SOLID**, and **YAGNI** across all features and refactors.
- Eliminate magic numbers and hardcoded user-facing strings:
  - Centralize spacing, sizing, and radii in `lib/src/core/design_system/theme/design_tokens.dart` (`AppSpacing`, `AppRadius`, `AppSizing`).
  - Centralize playback behavior thresholds in `lib/src/features/playback/engine/playback_constants.dart`.
  - Route all user-facing text through `AppLocalizations.of(context).tr('<key>')` across all 4 locales (`en`, `ru`, `uz`, `es`), except static developer credits (`'Shokh'` and `'Software Engineer'`).

## 2. Mandatory UI & Architecture Boundaries
- Always import `package:material_ui/material_ui.dart` — **never** `package:flutter/material.dart`.
- Never call UI APIs (`Navigator`, `AppSnackBar`, `ScaffoldMessenger`, `BuildContext`) from repositories or services.
- Keep `core/` infrastructure-only. Data, repositories, media models, and playback engine code must remain UI-free and must not import `app/` composition, regardless of their physical folder.
- Put new behavior in the owning feature (`library`, `playback`, `playlists`, `listening_history`, `lyrics`, `metadata`, `appearance`, `equalizer`, `backup`, `settings`, `home`, or `search`); `app/` composes modules but is not a domain owner.
- Never block `main()` on `MusicPlayer.init()`; keep startup non-blocking and install `ErrorLogger.instance.installGlobalHandlers()`.
- Guard async UI actions (import, restore, delete, tag save) with single-flight loading flags and `try/catch` user feedback.

## 3. Data Integrity, Concurrency & Execution Scope
- **Safe file mutation**: Never destructively modify user audio before validation and a verified recovery backup. Reject unsupported/malformed tag layouts without touching the source file; distinguish embedded tag writes, MediaStore-only updates, unsupported formats, permission denial, and failure.
- **Side-effect-free reads**: Never silently prune temporarily unavailable track references (unmounted SD card, scan filter, transient permission loss) during reads. Remove references only on confirmed deletion or explicit user cleanup.
- **Single playback coordinator**: Route UI, media-session, notification, widget, headset, and focus actions through `MusicPlayer` (`JustAudioPlayer`); adapters (`MeloplayAudioHandler`) delegate commands rather than bypassing wrapper persistence, relative ducking, or fade semantics.
- **Validated persistence**: Validate imported backup schemas (version, types, bounds) before mutation, support Merge vs Replace semantics, never fall back to colliding raw IDs on cross-device restores, and prefer typed results over swallowed errors.
- **Execution scope**: Preserve compatibility, user data, and existing feature behavior. Never commit unrelated work, push, merge, tag, or publish without explicit authorization.

## 4. Verification Loop
- Run targeted relevant tests during implementation. Before handoff run `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze --fatal-infos` (**0 issues**), full `flutter test`, and affected Android native tests. For native tests, run `flutter build apk --debug --config-only` first, then from `android/` use `./gradlew :app:testDebugUnitTest` (POSIX) or `.\gradlew.bat :app:testDebugUnitTest` (PowerShell).
- Never weaken lint or test assertions to pass. Explicitly report any checks blocked by missing devices/SDK/credentials.

## 5. Git, Conventional Commits & SemVer Governance
- Use **Conventional Commits**: `feat(<scope>):`, `fix(<scope>):`, `refactor(<scope>):`, `test(<scope>):`, `docs:`, `chore:`, `release:`.
- Follow **Semantic Versioning (`MAJOR.MINOR.PATCH+BUILD`)**:
  - `MAJOR`: breaking user-facing/API/data compatibility changes (internal backwards-compatible refactors do not require a major bump).
  - `MINOR`: backwards-compatible new features.
  - `PATCH`: bug fixes, performance/stability improvements, and polish.
  - Always increment `+BUILD` monotonically on every tagged release.
- **Tagging rule**: Only create and push annotated release tags (`vX.Y.Z`) when explicitly cutting a release (follow the `meloplay-release` skill).

## 6. Reliability & Edge-Case Guardrails
- **Async & UI lifecycle**: Capture `widget.*` fields before `await`, check `if (!mounted) return;` after every `await`, wrap `_load*` methods in `try/catch`, and never mutate `ScrollController` or `ValueNotifier` synchronously during `build`, `didUpdateWidget`, or `LayoutBuilder.builder` (defer via `addPostFrameCallback`). Use generation guards in non-UI async layers.
- **Route transitions**: Never instantiate `CurvedAnimation` inside `PageRouteBuilder.transitionsBuilder`; use `animation.drive(CurveTween(...))`.
- **Audio player contracts**: Never `await _player.play()` as a completion gate in `just_audio`, handle `ProcessingState.completed` explicitly, use relative ducking that never raises quiet volume, and extract pure Dart state machines (`PlayCountTracker`) for unit testing.
- **Hostile-case testing**: Add unit/widget/JVM tests covering failure and edge cases (stale async responses, colliding IDs, malformed tags/backups, paused replays, `LoopMode.one`, errors thrown), not just happy paths.
