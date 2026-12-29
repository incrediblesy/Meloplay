# Changelog

All notable changes to Meloplay are documented in this file.
Unreleased changes on `main` are listed under **Unreleased** and are not shipped until a tagged release is published.

## [Unreleased]

## [2.4.8] - 2026-12-30

- Fixed card-contained settings tiles retaining their internal horizontal padding while standalone sheet tiles align to content edges.
- Added frozen 2.4.6 backup-v3 restore compatibility coverage, malformed-storage and parser resilience suites, and 10k-song performance budgets.
- Added CI lockfile verification, a 50% line-coverage floor, full debug APK build validation, and workflow timeouts.
- Documented stability practices, immutable release tags, and the Flutter/AGP Kotlin compatibility flags.

## [2.4.7] - 2026-12-25

- Hardened playback coordination with atomic checkpoints, serialized queue commands, safe restore of temporarily unavailable tracks, and corrected play-count/accounting edge cases.
- Made backup recovery fail-closed, preserved local custom seed on merge, hardened playlist cover storage, and redacted diagnostic logs and exports.
- Fixed Android tag recovery journals, API 29 MediaStore consent handling, MediaStore query null/64-bit safety, bounded artwork/widget loading, and release signing validation.
- Corrected album grouping, media-index cache invalidation, ID3/MP4 metadata and lyrics parsing, `.lrc` sidecar lookup, LRCLIB error handling, and M3U export.
- Enforced architecture boundaries with dependency injection, storage/repository contracts, and automated guardrails across presentation and app widgets.
- Standardized the design system: canonical typography scale, 48dp controls, shared cards/tiles/sheets/loading/error states, motion tokens, semantic artwork/input colors, unified sorting sheets, and consistent page chrome/top spacing.
- Localized remaining strings across `en`, `ru`, `uz`, and `es`, improved accessibility/reduced-motion behavior, tuned the playback header/dock layout, and made lyrics controls responsive on narrow screens.
- Added regression tests, architecture guardrails, design-system consistency tests, and light/dark golden baselines.

## [2.4.6] - 2026-12-17

- Split Now Playing into shared artwork and minimal layouts, added a compact Up Next row, and added playback option controls to the compact player.
- Unified song row metrics across Library views, made the Songs toolbar responsive with separate count and duration lines, and improved alphabet jump accuracy.
- Refined synced lyrics tracking and caching, artwork coloring, and player surface theming.
- Improved mini-player spacing, scroll insets, and localized accessibility labels.

## [2.4.5] - 2026-12-16

- Replaced the custom Now Playing transition with a single full-screen slide and instant navigation when reduced motion is enabled.
- Refined the mini-player and shared Now Playing controls. Lyrics replace the artwork in place, the utility dock includes Queue, and Immersive retains its edge-to-edge artwork with a solid background.
- Updated all four player previews and streamlined Themes with a shorter preview, a Player Appearance shortcut, active palette feedback, and a scoped reset confirmation.
- Improved layout and text handling across Library, Home, Search, and dialogs.

## [2.4.3] - 2026-12-10

- Hardened startup and playback recovery paths for durable storage and playback accounting.
- Completed feature-first architecture reorganization across playback, library, metadata parsers (ID3, MP4, Vorbis), listening history, lyrics, search, playlists, backup, and settings.
- Smoothed mini-player-to-player sheet transitions by keeping the `sourceRect` container transform while removing per-frame shadow blur and `Opacity` `saveLayer` passes, isolating `PlayerPage` background gradient repaints, lowering immersive backdrop decode size, and pre-warming ambient colors from the mini-player bar.

## [2.4.2] - 2026-12-10

- Playback activity retries use durable IDs and recover interrupted writes without double-counting.
- All-time listening duration survives daily history pruning. Artist and album rankings now aggregate the full listening dataset before applying limits.
- JSON backup format v3 covers playlists and artwork, listening statistics, lyrics overrides and timing, and user preferences. Restore validates the payload before writing and keeps crash-safe Merge and Replace modes.
- Legacy exported backups are unsupported. Normal app upgrades keep existing on-device data.

## [2.4.1] - 2026-12-10

### Reliability, Concurrency & Security
- **Lossless backup rollback & deferred cover cleanup**: `BackupService` now snapshots complete raw playlist records (stable IDs, counter, smart rules, descriptions, pin order, cover paths, and raw offline/online track IDs) and defers cover file deletion until after transaction commit.
- **Zone-aware `StorageMutationCoordinator`**: Replaced boolean lock with a FIFO queue and per-coordinator `Zone` re-entrancy detection shared across `SongRepository`, `PlaylistDB`, and `BackupService`; fixed nested coordinator calls in `SongRepository.deleteSong` via `PlaylistDB.removeSongFromAllPlaylistsUnlocked`.
- **Idempotent playback accounting**: `PlaybackAccountingCoordinator` and `SongRepository.recordQualifiedPlayAndActivity` now use stable playback instance tokens (queue-reorder safe), pause play-count accumulation on flush, roll back partial listening-stat writes on failure, deduplicate by `activityId`, and retry failed deltas independently of the current track and during shutdown (`flushAndDrain`).
- **Hardened playlist cover storage**: `PlaylistCoverStorage` enforces canonical path containment (blocking symlinks, traversal, and sibling prefix collisions), bounded header + `dart:ui` decode verification (rejecting truncated/corrupted payloads and decompression bombs > 4096×4096), atomic unique filenames, and persistent-only storage.
- **Strict smart playlist validation**: Enforced valid field/operator matrices, numeric ranges, and supported schemas before UI save, `PlaylistDB` persistence, evaluation, and backup import.

### Features & UI Polish
- **Canonical album grouping (`AlbumGrouper`)**: Unified `albumArtist` grouping, multi-disc compilation unification, distinct-edition isolation, and disc/track ordering across Home, Library, and Search; fixed Album/Artist navigation with negative or missing MediaStore IDs and duplicate Hero tag collisions.
- **Per-period Listening Insights & All Time**: Added `dailySongPlaysKey` tracking and `All time` period so Listening time, Total plays, Activity chart, Top Artists, Top Albums, and Most Played all filter by Today / 7 days / 30 days / All time, with previous-period delta comparisons and tap-to-open Artist/Album navigation.
- **Upgraded Player Layouts & Live Style Switcher**: High-res embedded cover loading up to `1440px` for Immersive mode with stronger top vignette and white header/status-bar legibility, flat pure-black Minimal layout with hairline artwork border, realistic Vinyl grooves/sheen/tonearm with gapless track transitions, in-player live Style Switcher sheet, synced Player Appearance previews, swipe-up Up Next pill with full-screen Queue expansion, mini-player queue button toggle, and deep Settings search.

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
