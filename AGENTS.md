# Meloplay — Agent Instructions

This repository is **Meloplay**, an offline-first Android music player built with Flutter, Dart, and Kotlin (`just_audio`, `audio_service`, `flutter_bloc`, Hive, and a native Android MediaStore/ID3 engine).

## Code Ownership
- `lib/src/app/` owns bootstrap/recovery sequencing, GetIt registration, routing, and the retained navigation shell.
- `lib/src/core/` is infrastructure and design-system code; it must not become a feature catch-all.
- `lib/src/shared/` owns cross-feature shared code: `media/` for neutral media models, the canonical MediaStore/index boundary, artwork, and reusable media UI; `presentation/` for reusable app-wide presentation widgets. Feature-specific behavior belongs under `lib/src/features/`, not `core/shared/`.
- Feature behavior belongs under `lib/src/features/` (`home`, `library`, `playback`, `playlists`, `listening_history`, `lyrics`, `metadata`, `appearance`, `equalizer`, `backup`, `settings`, or `search`). Data/engine code remains UI-free and cannot import app composition.

## Instruction Precedence
1. Explicit user/system instructions always take precedence.
2. Repository rules in [`.agents/rules/meloplay-core.md`](.agents/rules/meloplay-core.md) and [`.agents/rules/dart-flutter.md`](.agents/rules/dart-flutter.md) define mandatory invariants.
3. Domain skills in `.agents/skills/` provide scoped workflows:
   - [`meloplay-architecture`](.agents/skills/meloplay-architecture/SKILL.md)
   - [`meloplay-audio-and-storage`](.agents/skills/meloplay-audio-and-storage/SKILL.md)
   - [`meloplay-ui-consistency`](.agents/skills/meloplay-ui-consistency/SKILL.md)
   - [`meloplay-quality-and-testing`](.agents/skills/meloplay-quality-and-testing/SKILL.md)
   - [`meloplay-performance`](.agents/skills/meloplay-performance/SKILL.md)
   - [`meloplay-release`](.agents/skills/meloplay-release/SKILL.md)

## Workflow & Definition of Done
- Work implementation-first: **IMPLEMENT → TEST → FIX → VERIFY → NEXT**.
- Always inspect `git status`, current branch, and `HEAD` before making changes; resume incomplete work from actual checkout and test evidence.
- Never claim unexecuted commands, device runs, or builds succeeded.
- Ordinary local reversible edits do not require per-step confirmation, but **never** commit, push, merge, tag, publish, modify remote settings, or touch signing secrets without explicit authorization.

## High-Risk Boundaries
- **UI imports**: Always import `package:material_ui/material_ui.dart` — never `package:flutter/material.dart`.
- **Localization**: Route all user-facing strings through `AppLocalizations.of(context).tr('<key>')` across all 4 locales (`en`, `ru`, `uz`, `es`).
- **Audio file writes**: Never mutate user audio before validation, persistent recovery backup (`noBackupFilesDir/tag_recovery`), transaction journaling, and full-file + audio-payload SHA-256 verification.
- **Storage & Backup**: Keep `HiveBox.backupPreferenceKeys` and `BackupService.allowedSettingsKeys` synchronized. Never silently prune unavailable local tracks on read. Maintain durable pre-restore journaling in `BackupService`.
- **Network & Signing**: Offline playback must never require internet. Restrict update metadata URLs to official HTTPS GitHub release paths. Never weaken release signing or certificate fingerprint checks.

## Verification Commands (Pinned Flutter `3.50.1`, Gradle `9.5.0`)
```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test --coverage
flutter build apk --debug
cd android && ./gradlew :app:testDebugUnitTest && cd ..
```
