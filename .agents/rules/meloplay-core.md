---
trigger: always_on
description: Always-on core engineering, architecture, verification, and release governance rules for Meloplay.
---

# Meloplay Core Rules

## 1. Engineering Principles
- Follow **DRY**, **SOLID**, and **YAGNI** across all features and refactors.
- Eliminate magic numbers and hardcoded user-facing strings:
  - Centralize spacing, sizing, and radii in `lib/src/core/theme/design_tokens.dart` (`AppSpacing`, `AppRadius`, `AppSizing`).
  - Centralize playback behavior thresholds in `lib/src/core/constants/playback_constants.dart`.
  - Route all user-facing text through `AppLocalizations.of(context).tr('<key>')` across all 4 locales (`en`, `ru`, `uz`, `es`), except static developer credits (`'Shokh'` and `'Software Engineer'`).

## 2. Mandatory UI & Architecture Boundaries
- Always import `package:material_ui/material_ui.dart` — **never** `package:flutter/material.dart`.
- Never call UI APIs (`Navigator`, `AppSnackBar`, `ScaffoldMessenger`, `BuildContext`) from repositories or services.
- Never block `main()` on `MusicPlayer.init()`; keep startup non-blocking and install `ErrorLogger.instance.installGlobalHandlers()`.
- Guard async UI actions (import, restore, delete) with single-flight loading flags and `try/catch` user feedback.

## 3. Automated Verification Loop
- After every code change, run `flutter analyze --fatal-infos` (**0 issues**) and `flutter test` (**100% passing**) and iterate on any failures before finishing.

## 4. Git, Conventional Commits & SemVer Governance
- Use **Conventional Commits**: `feat(<scope>):`, `fix(<scope>):`, `refactor(<scope>):`, `test(<scope>):`, `docs:`, `chore:`, `release:`.
- Follow **Semantic Versioning (`MAJOR.MINOR.PATCH+BUILD`)**:
  - `MAJOR`: breaking storage/architecture overhaul.
  - `MINOR`: backwards-compatible new features (e.g. Folder Blacklist, Home Widget, Android Auto).
  - `PATCH`: bug fixes, performance/stability improvements, and polish.
  - Always increment `+BUILD` monotonically on every tagged release.
- **Tagging rule**: Only create and push annotated release tags (`vX.Y.Z`) when explicitly cutting a release (never tag work-in-progress commits; use the `meloplay-release` skill).

## 5. Reliability & Edge-Case Guardrails
- **Async & UI lifecycle**: Capture `widget.*` fields before `await`, check `if (!mounted) return;` after every `await`, wrap `_load*` methods in `try/catch` so loading spinners never hang, and never mutate `ScrollController` or `ValueNotifier` synchronously during `build`, `didUpdateWidget`, or `LayoutBuilder.builder` (defer via `addPostFrameCallback`).
- **Route transitions**: Never instantiate `CurvedAnimation` inside `PageRouteBuilder.transitionsBuilder` (leaks status listeners); use `animation.drive(CurveTween(...))` instead.
- **Shared state & cross-cutting filters**: Scope shared BLoC/Cubit detail states by entity ID (e.g., `playlistId`) or return results directly from async methods. Whenever adding a filter or persisted setting (e.g., folder blacklist, loop/shuffle mode), update every consumer (`SearchRepository`, `MeloplayAudioHandler`, `BackupService`, `ScanPage`) so nothing bypasses it.
- **Audio player contracts**: Never `await _player.play()` in `just_audio` (it only resolves on pause/stop/complete), handle `ProcessingState.completed` explicitly, and extract pure Dart state machines (like `PlayCountTracker`) out of platform wrappers so edge cases are unit-tested.
- **Hostile-case testing**: For every new feature or bug fix, add unit/widget tests covering failure and edge cases (rapid skips/taps, `LoopMode.one`, ID collisions, errors thrown, and mid-flight state changes), not just the happy path.
