---
name: meloplay-quality-and-testing
description: >-
  Guides testing, static analysis, localization hygiene, and documentation hygiene
  for Meloplay. Use when adding tests, fixing lints, updating dependencies, or
  completing a refactor or feature.
---

# Meloplay Quality & Testing

## 1. Static Analysis & Formatting
- Enforce `dart format --output=none --set-exit-if-changed lib test` and `flutter analyze --fatal-infos` (**0 issues**) under `analysis_options.yaml` (`strict-casts`, `strict-inference`, `strict-raw-types`, `always_declare_return_types`, `avoid_dynamic_calls`, `cancel_subscriptions`, `close_sinks`, `prefer_const_constructors`, `prefer_const_declarations`, `prefer_final_locals`, `prefer_single_quotes`, `unawaited_futures`, `use_super_parameters`).
- Avoid `dynamic` where concrete types are known; prefer `final` locals and `const` constructors.

## 2. Testing Strategy
Mirror `lib/src/` under `test/src/` and pure Kotlin logic under `android/app/src/test/kotlin/com/sy/meloplay/`:
- **Native JVM Tests**: Test `Mp3TagPatcher` (`Id3TagEditorTest.kt`) with disposable temp fixtures (ID3v2.3/v2.4, Unicode, artwork preservation, audio SHA-256 verification, malformed/unsync/encrypted/empty rejection) via `cd android && ./gradlew :app:testDebugUnitTest`.
- **Helpers, Services & Storage**: Unit test `LrcParser`, `M3uHelper`, `OnlineLyricsService`, `UpdateCheckService` (including official HTTPS URL validation & ABI selection), `ErrorLogger` (byte cap & path redaction), `PlayCountTracker`, `PlaylistDB` (side-effect-free reads & unavailability preservation), `BackupService` (schema validation, colliding IDs, preview, merge/replace, rollback), `SongRepository`, and `AppRouter`.
- **BLoCs & Cubits**: Test initial, success, error, and race/edge cases (including `SearchBloc` latest-query-wins and immediate empty clear).
- **Architecture & Parity Guardrails**: Maintain UI/layer boundaries (`architecture_guardrails_test.dart`), `HiveBox.backupPreferenceKeys` parity (`backup_service_test.dart`), and exact 4-locale key + `{placeholder}` parity (`app_localizations_test.dart`).
- **Widgets & Accessibility**: Test shared widgets/screens (`SeekBar`, `UpNextSheet`, `MostPlayedPage`, `AlphabetScrubber`, `ErrorLogsSheet`) for semantics, adaptive sizing, and zero overflow. Verify hardware/OS behavior (audio focus, battery stats, TalkBack, system bars, widget) on a physical Android device in release/profile mode.

## 3. Iteration & Documentation Hygiene
- Run targeted tests while iterating; run full `dart format`, `flutter analyze --fatal-infos`, `flutter test`, and `./gradlew :app:testDebugUnitTest` at batch boundaries and before handoff.
- Update `README.md` and `.agents/` docs in place so claims match actual implemented behavior.
