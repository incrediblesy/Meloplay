# Meloplay — Agent Instructions

Meloplay is an Android-only, offline-first local music player written in Flutter/Dart with a native Kotlin MediaStore/ID3 engine. It uses `material_ui`, `flutter_bloc`, `get_it`, `hive_ce`, `just_audio`, and `audio_service`. CI pins Flutter `3.50.1`, Dart `>=3.14`, Temurin JDK 17, and Gradle `9.5.0`.

## Start Here
- `lib/main.dart` delegates to `lib/src/app/bootstrap/app_bootstrap.dart`. Startup must stay non-blocking (never await `MusicPlayer.init()` in `main`).
- Composition lives in `lib/src/app/` (`di/service_locator.dart`, `navigation/`, `shell/`); it wires features and is not a domain owner.
- `lib/src/core/` contains design-system tokens, localization, storage/recovery primitives, diagnostics, platform adapters, and update checks. It is infrastructure-only.
- `lib/src/shared/media/` owns neutral media models, the MediaStore gateway/index, canonical album grouping, artwork, and reusable media UI. `lib/src/shared/presentation/` owns app-wide widgets. There is no `core/shared/`.
- Feature behavior belongs in `lib/src/features/<feature>/`: `appearance`, `backup`, `equalizer`, `home`, `library`, `listening_history`, `lyrics`, `metadata`, `playback`, `playlists`, `search`, `settings`. Data, repository, and engine code stays UI-free and must not import `lib/src/app/` or UI APIs (`BuildContext`, `Navigator`, messengers).
- Read `docs/ARCHITECTURE.md` before changing playback coordination, tag recovery, backup/restore, playback accounting, lyrics resolution, or appearance. Stability, CI, coverage, device-matrix, and release practices live in `docs/STABILITY.md`.
- Mandatory invariants live in `.agents/rules/*.md`. Scoped workflows live in `.agents/skills/`: project skills are named `meloplay-*`; curated official Flutter/Dart skills are named `flutter-*` / `dart-*`. Precedence: user instructions → `.agents/rules/` → project `meloplay-*` skills → generic official skills.
- The Dart MCP server is configured in `opencode.jsonc` for analyzer diagnostics, tests, formatting, and runtime inspection/hot reload. Use project commands for verification and reporting.

## Non-Negotiables
- Import `package:material_ui/material_ui.dart`; never `package:flutter/material.dart`.
- Route all user-facing strings through `AppLocalizations.of(context).tr('<key>')` and update all four locales (`en`, `ru`, `uz`, `es`). Use `AppSpacing`/`AppRadius`/`AppSizing` from `design_tokens.dart` instead of new magic numbers.
- Playback actions from UI, notifications, widget, headsets, audio focus, and timers route through `MusicPlayer`/`JustAudioPlayer`; `MeloplayAudioHandler` delegates rather than bypassing it. Never `await player.play()` as a completion gate.
- Never mutate user audio before validation, a verified recovery backup (`noBackupFilesDir/tag_recovery`), journaling, and full-file + audio-payload SHA-256 verification. Reject unsupported or malformed tag layouts before touching the source.
- Reads must not silently prune temporarily unavailable tracks. Keep `HiveBox.backupPreferenceKeys` and `BackupService.allowedSettingsKeys` synchronized; restore accepts only validated version-3 backups and requires durable pre-restore journaling.
- Offline playback must never require internet. Restrict update metadata to official HTTPS GitHub release paths and never weaken release signing or certificate verification. Never commit keystores, `key.properties`, or other secrets.
- Never commit, merge, push, tag, publish, or modify remote settings without explicit authorization. **Pushing a `v*` tag triggers the release workflow, which builds, signs, and publishes a GitHub Release**; release only through the `meloplay-release` skill.

## Commands & Verification
Inspect `git status`, branch, and `HEAD` first and preserve unrelated work. Never claim a command, build, or device run you did not execute. From the repo root, the CI gate runs in this order:

```sh
flutter pub get # only when dependencies or lockfile changed
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos # 0 issues required
flutter test --coverage
flutter build apk --debug --config-only # before direct Gradle tests on a clean checkout
cd android && ./gradlew :app:testDebugUnitTest
```

- On Windows PowerShell, use the batch wrapper:
```powershell
Push-Location android
.\gradlew.bat :app:testDebugUnitTest
Pop-Location
```
- Focused Dart tests: `flutter test test/src/core/l10n/app_localizations_test.dart` or `flutter test <test_file> --plain-name "<test name>"`.
- Focused Kotlin test (from `android/`): `.\gradlew.bat :app:testDebugUnitTest --tests "com.sy.meloplay.metadata.Id3TagEditorTest"`.
- Run a full `flutter build apk --debug` when UI/build configuration, the manifest, Gradle files, or plugins change. For visual changes, inspect rendered screens at representative sizes/text scales; passing widget tests alone is not enough.
- Report widget renders and physical-device checks separately. Audio focus/battery behavior, Scoped Storage dialogs, TalkBack, system bars, and the home-screen widget require a physical Android device.

## Testing Map
- Mirror `lib/src/` under `test/src/`; native JVM tests live under `android/app/src/test/kotlin/com/sy/meloplay/`. Use disposable temp fixtures for tag-editor tests.
- Every bug fix needs a regression test. Test BLoC/Cubit races and failure/edge cases, not just happy paths.
- Preserve cross-cutting guardrails: `test/src/core/architecture/architecture_guardrails_test.dart`, `test/src/core/l10n/app_localizations_test.dart`, backup-key parity in `backup_service_test.dart`, and Hive CE compatibility fixtures.
- Run targeted tests while iterating; before handoff run the full format, analyze, Flutter test, and affected Android native test commands.
