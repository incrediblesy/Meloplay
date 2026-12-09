# Changelog

All notable changes to Meloplay are documented in this file.
Unreleased changes on `main` are listed under **Unreleased** and are not shipped until a tagged release is published.

## [Unreleased]

## [2.4.0] - 2026-12-09

### Reliability & Security
- **Crash-safe MP3 tag recovery**: Persistent recovery backups in `noBackupFilesDir/tag_recovery`, fsynced transaction journals, synchronized startup reconciliation, and full-file + audio-payload SHA-256 verification before backup cleanup.
- **Durable backup restore**: Consistent `Replace` mode (replaces playlists, favorites, and play counts even when empty), mode-aware restore preview, durable pre-restore recovery journal (`pendingRestoreJournal`), and serialized repository mutations.
- **Playback queue consistency**: Serialized queue mutations with post-engine-commit updates, load-generation guards, engine reconciliation on failure, and optimistic reorder rollback in `PlayerBloc`.
- **Network & diagnostic hardening**: Strict HTTPS official GitHub release URL/SemVer validation, redirect blocking, total request deadlines and 512 KiB response caps on update & LRCLIB requests, no incompatible split-APK fallback, and expanded diagnostic redaction (paths, `content://`/`file://` URIs, URL credentials, Bearer tokens).

### Features
- **Embedded lyrics (offline)**: Bounded read-only extraction of MP3 ID3v2.3/v2.4 (`USLT`/`SYLT`), FLAC/OGG Vorbis comments, and M4A `©lyr` lyrics with deterministic priority (`.lrc` → embedded → cached → optional LRCLIB).
- **ReplayGain normalization**: Read-only ReplayGain tag parsing across MP3, FLAC, OGG/Opus, and M4A with Off / Track / Album modes and safe attenuation-only clipping prevention.
- **Recent albums & local listening stats**: Deduplicated recently played albums and bounded 90-day local daily/weekly/monthly listening statistics derived from active playback sessions.

### CI & Developer Experience
- Pinned Flutter `3.50.1` and Gradle `9.5.0` in CI and release workflows; added Dart formatting, coverage reporting, Android JVM unit tests, Dependabot configuration, and root `AGENTS.md`.

## [2.3.1] - Released
- Bug fixes, UI/UX refinements, and release verification improvements.

## [2.3.0] - Released
- Native Android MediaStore library engine, staged MP3 ID3 tag editor, backup & restore, online lyrics (LRCLIB), and home screen widget enhancements.
