---
trigger: glob
globs: "lib/**/*.dart, test/**/*.dart"
description: Dart and Flutter static analysis, performance, lifecycle, and testing standards for Meloplay.
---

# Meloplay Dart & Flutter Rules

## 1. Strict Static Analysis (`analysis_options.yaml`)
- Zero warnings/infos under `flutter analyze --fatal-infos` with `strict-casts`, `strict-inference`, `strict-raw-types`, and:
  - `always_declare_return_types`, `avoid_dynamic_calls`, `unawaited_futures`, `cancel_subscriptions`, `close_sinks`, `prefer_const_constructors`, `prefer_const_declarations`, `prefer_final_locals`, `prefer_single_quotes`, `use_super_parameters`.
- Always type-check Hive/JSON maps (`if (data is Map)`) instead of indexing `dynamic`.
- Always `await` or explicitly wrap fire-and-forget futures with `unawaited(...)`.

## 2. Lifecycle, State & Performance
- Dispose every `AnimationController`, `ScrollController`, `TextEditingController`, `TabController`, `StreamSubscription`, and `WidgetsBindingObserver` in `dispose()`.
- Inside modal bottom sheets, own `TextEditingController`s inside a `StatefulWidget` so disposal happens after the exit animation completes.
- Use `CurrentSongScope` (`InheritedModel`) rather than per-row `BlocSelector`s in song lists, and wrap high-frequency progress widgets (`SeekBar`, `PlayerBottomAppBar`) in `RepaintBoundary`.
- Keep `PlayerBloc` stream subscriptions attached *before* `await _player.init()` and cross-check transient index events against `MusicPlayer.currentMediaItem`.

## 3. Testing Requirements
- Mirror `lib/src/` structure under `test/src/`.
- **When to test (required):**
  - Pure-Dart logic, parsers, helpers, and repositories (`BackupService`, `M3uHelper`, `LrcParser`, `SongRepository`).
  - BLoC/Cubit state transitions (initial, success, error, and empty/edge cases).
  - Every bug fix (include a regression test that would have failed before the fix).
  - Cross-cutting parity & boundary guardrails (`HiveBox.backupPreferenceKeys`, 4-locale parity in `app_localizations_test.dart`, `architecture_guardrails_test.dart`).
- **When NOT to test (verify manually on device instead):**
  - Purely visual layout/styling tweaks (colors, spacing, icons) with no conditional logic.
  - Native Android Kotlin code (`MediaLibraryPlugin.kt`, `MeloplayAppWidgetProvider.kt`), Scoped Storage dialogs, and hardware `just_audio` playback.
  - Trivial one-line getters, constants, or third-party library internals.
