---
name: meloplay-release
description: >-
  Repeatable release procedure for Meloplay: SemVer version bumping, metadata
  sync, verification loop, Conventional Commit, annotated Git tag, and push.
  Use when cutting a new release (e.g. v2.0.x, v2.1.0).
---

# Meloplay Release Workflow

Only execute this workflow when **explicitly authorized** by the user to cut a release.

## 1. Determine SemVer Bump (`MAJOR.MINOR.PATCH+BUILD`)
- Check current version in `pubspec.yaml` and latest tag via `git tag --sort=-v:refname`.
- Choose bump:
  - `PATCH` (`2.3.x`): bug fixes, stability, performance, UI polish.
  - `MINOR` (`2.x.0`): backwards-compatible new user-facing features.
  - `MAJOR` (`x.0.0`): breaking user-facing/API/data compatibility changes.
- Increment `+BUILD` monotonically by 1.

## 2. Sync Version & Docs
- Update `version:` in `pubspec.yaml`.
- Sync `OnlineLyricsService._userAgent` (`lib/src/features/lyrics/data/online_lyrics_service.dart`).
- Update `README.md` and affected `.agents/skills/*/SKILL.md` files if user-facing features or behavior changed.
- Add a dated entry to `CHANGELOG.md` and verify the release branch and tag against the remote.

## 3. Automated Verification Gate
Run and require **100% pass** before committing or tagging:
```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test
flutter build apk --debug --config-only
cd android && ./gradlew :app:testDebugUnitTest
```
On Windows PowerShell, run the native step from `android/` with `.\gradlew.bat :app:testDebugUnitTest` (or `Push-Location android; .\gradlew.bat :app:testDebugUnitTest; Pop-Location`).

## 4. Official Signing & CI Policy
- Local verification does not require an APK build. Pushing a version tag starts the signed build and publish workflow in GitHub Actions. Check its result separately from the local test gate.
- Official releases (`.github/workflows/release.yml`) **fail closed** if any of `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `ANDROID_STORE_PASSWORD`, or `ANDROID_SIGNING_CERT_SHA256` is missing, if tag != `pubspec.yaml` version, or if any split APK is debug-signed or its signer SHA-256 does not match the expected certificate (`REQUIRE_RELEASE_SIGNING=true` + `apksigner verify --print-certs`).
- CI verifies all 3 split APKs (`arm64-v8a`, `armeabi-v7a`, `x86_64`), generates `SHA256SUMS.txt`, cleans up temporary signing files, and scopes `contents: write` strictly to the `publish_release` job.

## 5. Commit, Tag & Push (Only When Explicitly Approved)
Review `git status` and stage explicit files rather than blind `git add -A`:
```sh
git status --short
git add <reviewed files>
git commit -m "release: vX.Y.Z - <concise summary>"
git tag -a vX.Y.Z -m "Release vX.Y.Z"
git push origin main vX.Y.Z
```
- Published tags are immutable. Never force-push or move a tag unless the release workflow failed without publishing a GitHub Release and the user explicitly approves the rewrite.
