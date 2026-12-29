# Meloplay Stability & Maturity Playbook

This document captures the non-feature hardening practices for Meloplay: release protection, regression coverage, device validation, performance budgets, and documentation hygiene.

## 1. Release Pipeline

- `CI` runs on pushes and pull requests:
  - lockfile consistency (`git diff --exit-code -- pubspec.lock`)
  - Dart formatting
  - `flutter analyze --fatal-infos`
  - `flutter test --coverage` with a **50% line-coverage floor**
  - Android native JVM unit tests
  - full `flutter build apk --debug`
- `Release APK` runs only on `v*` tags and fails closed unless:
  - tag version exactly matches `pubspec.yaml`
  - all official signing secrets are present
  - all three split APKs are non-empty, non-debug-signed, and match the expected signing certificate SHA-256
- Published tags are immutable. Only move a tag when the release workflow failed and no GitHub Release was published, and only with explicit approval.
- Do not fight the Flutter 3.50/AGP 9 migrator: it automatically re-adds `android.builtInKotlin=false` and `android.newDsl=false` to `android/gradle.properties`. Keep them until the Flutter tool and plugins migrate to built-in Kotlin/new DSL; removing them locally only creates a dirty diff and the migrator restores them on the next build.

## 2. Device Validation Matrix

Physical/emulator checks are required for OS-dependent behavior. Minimum matrix:

| API | Focus |
| --- | --- |
| 29 | Scoped Storage consent, `RecoverableSecurityException`, MediaStore write/delete |
| 33?35 | Media permission prompts, foreground-service notifications, background playback |
| 37+ | Current device matrix, widget, system bars, TalkBack |

Scenarios to verify:
- permission denied or revoked mid-session
- SD card / removable volume unmounted with tracks in favorites, playlists, and saved queue
- audio focus loss, ducking, headset unplug, notification/media-button controls
- process kill during playback, tag edit, or backup restore, then restart recovery
- light / dark / AMOLED, `en` / `ru` / `uz` / `es`
- 320dp width, 2? text scale, TalkBack reading order
- home-screen widget after library changes and app icon switching

## 3. Automated Test Layers

- **Architecture guardrails** (`test/src/core/architecture/architecture_guardrails_test.dart`):
  - no `flutter/material.dart`
  - UI-free data/engine layers cannot import UI or `app/`
  - presentation cannot resolve service locator or storage/repository implementations
  - shared presentation cannot import features
  - feature presentation cannot import another feature?s presentation
- **Design-system consistency**:
  - typography scale bounds
  - 48dp button/icon touch targets
  - reduced-motion collapse
  - compact-density-aware list tiles
  - shared sort sheet behavior
  - responsive gallery layout at 320dp/2? text
  - light/dark golden baselines with a bounded 2% cross-platform raster tolerance
- **Data safety**:
  - frozen Hive 2.2.3 fixture compatibility
  - frozen backup v3 fixture from 2.4.6
  - malformed playlist records skipped without mutating storage
  - corrupt playback spool handling and retry retention
  - backup rollback/journal fail-closed behavior
- **Parser resilience**:
  - randomized byte payloads through metadata parsers
  - truncated/hostile ID3 headers
  - malformed `.lrc` strings
  - malformed backup payloads returning typed errors

## 4. Performance Guardrails

`test/src/core/performance/stability_budget_test.dart` guards:
- `AlbumGrouper.group` for a 10k-song library (< 5s generous budget)
- `SmartPlaylistEvaluator.evaluate` for 10k songs (< 5s generous budget)

Other bounded systems already covered by unit tests:
- artwork memory cache byte/entry bounds and invalidation
- media library index snapshot invalidation
- replay-gain metadata cache bounds
- playback accounting receipts and spool retention

## 5. Change Discipline

- Stability work does not introduce user-facing features.
- Every bug fix needs a regression test that would fail before the fix.
- Keep presentation on shared design-system primitives/tokens.
- Do not re-add direct `service_locator`, `AppStorage`, or repository access in presentation.
- Release notes and `CHANGELOG.md` stay synchronized with tags.
