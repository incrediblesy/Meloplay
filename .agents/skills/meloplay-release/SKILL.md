---
name: meloplay-release
description: >-
  Repeatable release procedure for Meloplay: SemVer version bumping, metadata
  sync, verification loop, Conventional Commit, annotated Git tag, and push.
  Use when cutting a new release (e.g. v2.0.x, v2.1.0).
---

# Meloplay Release Workflow

Follow these steps in order whenever cutting a release:

## 1. Determine SemVer Bump (`MAJOR.MINOR.PATCH+BUILD`)
- Check current version in `pubspec.yaml` and latest tag via `git tag --sort=-v:refname`.
- Choose bump:
  - `PATCH` (`2.0.x`): bug fixes, stability, performance, UI polish.
  - `MINOR` (`2.x.0`): new user-facing features.
  - `MAJOR` (`x.0.0`): breaking storage/architecture changes.
- Always increment `+BUILD` by 1.

## 2. Sync Version & Docs
- Update `version:` in `pubspec.yaml`.
- Sync the version string in `OnlineLyricsService._userAgent` (`lib/src/core/services/online_lyrics_service.dart`).
- If user-facing features or dependencies changed, update `README.md` and affected `.agents/skills/*/SKILL.md` files.

## 3. Automated Verification Gate
Run and require **100% pass** before tagging:
```sh
flutter analyze
flutter test
```
- `flutter analyze` must report **0 issues**.
- `flutter test` must pass **100%** of unit and widget tests.

## 4. Commit, Tag & Push
```sh
git add -A
git commit -m "release: vX.Y.Z - <concise summary>"
git tag -a vX.Y.Z -m "Release vX.Y.Z"
git push origin main vX.Y.Z
```
- Never force-push or move an already-published release tag unless explicitly instructed by the user.
