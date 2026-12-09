# Contributing to Meloplay

Thank you for your interest in contributing to Meloplay!

## Toolchain
- **Flutter SDK**: `3.50.1` (pinned in CI and release workflows)
- **JDK**: Temurin 17
- **Gradle**: `9.5.0` (configured in `android/gradle/wrapper/gradle-wrapper.properties`)
- **Platform**: Android (`minSdk` / `targetSdk` configured in `android/app/build.gradle.kts`)

## Local Verification
Run all checks before opening a pull request:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test --coverage
flutter build apk --debug --config-only
cd android && ./gradlew :app:testDebugUnitTest && cd ..
```

## Coding Conventions
- Import `package:material_ui/material_ui.dart` instead of `package:flutter/material.dart`.
- Route all user-facing strings through `AppLocalizations.of(context).tr('<key>')` across all four locales (`en`, `ru`, `uz`, `es`).
- Follow Conventional Commits (`feat:`, `fix:`, `refactor:`, `test:`, `docs:`, `chore:`).
- Include regression tests for every bug fix and new feature.
- Never commit signing keystores, `key.properties`, or credentials.
