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
- Always `await` or explicitly wrap fire-and-forget futures with `unawaited(...)`, and handle async errors explicitly (`unawaited` is not error handling).

## 2. Lifecycle, State & Performance
- Dispose every `AnimationController`, `ScrollController`, `TextEditingController`, `TabController`, `StreamSubscription`, and remove every `WidgetsBindingObserver` in `dispose()`.
- Inside modal bottom sheets, own `TextEditingController`s inside a `StatefulWidget` so disposal happens after the exit animation completes.
- Use generation/epoch guards for cancelable or latest-intent async work (e.g. `SearchBloc`, `ArtworkMemoryCache`, volume ramps) and bound cache/response sizes.
- Use `CurrentSongScope` (`InheritedModel`) rather than per-row `BlocSelector`s in song lists, wrap high-frequency progress widgets (`SeekBar`, `PlayerBottomAppBar`) in `RepaintBoundary`, and honor `MediaQuery.disableAnimationsOf(context)` for reduced motion.
- Keep `PlayerBloc` stream subscriptions attached *before* `await _player.init()` and cross-check transient index events against `MusicPlayer.currentMediaItem`.

## 3. Testing Requirements
- For visual changes, inspect a rendered screen at representative size and text scale. Check the visible line, labels, and icons as well as widget bounds and touch targets. Report widget renders and on-device verification separately.
- Mirror `lib/src/` structure under `test/src/` and test pure Kotlin native logic under `android/app/src/test/kotlin/com/sy/meloplay/`.
- **When to test (required):**
  - Pure-Dart logic, parsers, helpers, and repositories (`BackupService`, `PlaylistDB`, `M3uHelper`, `LrcParser`, `SongRepository`, `PlayCountTracker`, `UpdateCheckService`, `ErrorLogger`).
  - Pure Kotlin native logic (`Mp3TagPatcher` / `Id3TagEditorTest.kt`) using disposable temp fixtures only.
  - BLoC/Cubit state transitions including latest-query-wins races, stale errors, and empty/edge cases.
  - Widget accessibility, adaptive row/sheet sizing, semantics labels, and operation-confirmed UI feedback.
  - Every bug fix (include a regression test that would have failed before the fix).
  - Cross-cutting parity & boundary guardrails (`HiveBox.backupPreferenceKeys`, 4-locale parity in `app_localizations_test.dart`, `architecture_guardrails_test.dart`).
- **Verify on physical device when hardware/OS-dependent:**
  - Real `just_audio` audio focus/battery behavior, Scoped Storage system dialogs, TalkBack reading order, system bars, and home screen widget rendering.
