# Meloplay

A clean, fast, offline-first local music player for Android built with Flutter and Material 3 (`material_ui`).

## Highlights

- **Smooth Audio Playback & Revamped Player** — Powered by `just_audio` and `audio_service` with fade-in/fade-out transitions, gapless/queue playback, interactive finger-linked mini-player swipe-to-expand container transform, live horizontal swipe-to-skip artwork, source file metadata badge (`FLAC • 1024 kbps`), tap-to-open Album/Artist, SeekBar `H:MM:SS` & remaining-time toggle, playback speed control, shuffle, repeat modes, relative audio ducking, and monochrome notification/lock-screen controls.
- **Native Android MediaStore & Safe Staged MP3 Tag Engine** — Custom background-threaded Kotlin `MediaLibraryPlugin` & `Id3TagEditor` querying `MediaStore.Audio.*` (including `year`, `bitrate`, `mimeType`, `albumArtist`, `discNumber`), staged MP3 ID3v2.3/v2.4 tag editing (streaming audio payload with SHA-256 verification, recovery backup, and strict rejection of malformed/unsynchronized/encrypted/extended-header tags; non-MP3 formats update MediaStore metadata only), `ContentResolver.loadThumbnail`, background-threaded `ACTION_OPEN_DOCUMENT` file picker, Scoped Storage track deletion, and live `ContentObserver` auto-refresh.
- **Home Dashboard & Listening Insights** — Artwork-driven **Continue Listening** hero card, compact quick actions, interactive daily/weekly/monthly **Listening Activity** chart, **Recently Played Albums**, **Pinned Playlists**, **Recently Added**, customizable & reorderable Home sections, and a dedicated **Listening Insights** screen with period metrics and top tracks.
- **Rich Library Browsing & Canonical Album Grouping** — Browse **Songs** (adaptive 2-column layout on wide screens, Unicode/Cyrillic-aware A–Z fast scrubber, active sort pill, 3 list density levels: Compact / Comfortable / Spacious), **Albums** (canonical `AlbumGrouper` supporting `albumArtist`, multi-disc unification & disc/track ordering, compilation detection under `Various Artists`, and collision-free separation of distinct editions), **Artists**, **Genres**, **Folders**, and **Playlists**, with customizable & reorderable Library tabs and consistent Search grouping.
- **Playlists, Smart Playlists & Persistent Covers** — Create, edit, pin, and delete playlists with optional descriptions and persistent app-owned custom cover images (validated via bounded decode verification and canonical path containment), build rule-based **Smart Playlists** (AND/OR rules with live matching preview and strict schema validation), save the current queue as a playlist, and import/export `.m3u` / `.m3u8` playlists.
- **Material You Home Screen Widget** — Compact 4×1 / 4×2 home screen widget with dynamic Material You theming, rounded artwork, and instant media-button playback controls that work even when the app is backgrounded.
- **In-Player Queue & Metadata** — Reorderable **Up Next** bottom sheet (auto-scrolling to the active track) with one-tap Save as Playlist, full queue management with in-queue search, a detailed **Track Details** sheet, and an **Edit Tags** page.
- **Immersive Synced & Online Lyrics** — In-player lyrics view over the ambient artwork gradient with live line highlighting, tap-to-seek, ±0.5s timing offset adjustment, manual-scroll cooldown with "Back to current line", offline-first `.lrc` sidecar + Hive caching, and optional **LRCLIB** online lyrics lookup (synced, plain, and instrumental).
- **5-Band Equalizer & Sleep Timer** — Built-in Android audio equalizer with presets, named custom EQ presets, live glowing dock state, custom bands (including idle-state persistence), and a sleep timer with live countdown, quick `+5/+10 min` extend, **End of track**, and duration presets.
- **Themes, Player Appearance & Alternate App Icons** — Light, Dark, System, **Pure Black (AMOLED)**, **Material You** wallpaper dynamic colors (`dynamic_color`), **Follow Now Playing** artwork theming, custom seed colors, 4 dedicated **Player Appearance** layouts (**Classic**, **Immersive**, **Minimal**, **Vinyl**) with adjustable background intensity & floating mini-player, locally bundled `Inter` typography, and switchable alternate launcher icons (**Violet**, **Midnight**, **Emerald**, **Sunset**).
- **Performance & Accessibility** — Respects Android's system adaptive refresh rate policy and reduced-motion preferences, uses generation-guarded byte-budgeted LRU artwork caching, persistent tab state (`IndexedStack` + `AutomaticKeepAliveClientMixin`), `InheritedModel`-based `CurrentSongScope`, `48dp` interactive hit targets, and localized semantics/tooltips.
- **Multi-Language Localization, Diagnostics & In-App Updates** — Full UI localization in **English**, **Русский**, **O‘zbekcha**, and **Español** (verified by automated key-parity and hardcoded-string tests), built-in Error Logs viewer/exporter with path redaction, and ABI-aware GitHub Releases update checks over verified HTTPS URLs.
- **Scan Filters, Folder Blacklist & Validated JSON Backup** — Filter out short clips, small files, or noisy folders. Export favorites, manual and smart playlists with custom artwork and pin order, listening history and lifetime totals, lyrics overrides and timing offsets, equalizer presets, and user preferences.

Meloplay restores only the current JSON backup format (version 3, up to 32 MiB). **Legacy exported backups are unsupported.** Normal app upgrades keep existing on-device data; they do not require exporting or restoring a backup. **Merge** keeps existing playlists with the same name and combines counters without double-counting repeated imports. **Replace** overwrites the backed-up collections and settings. Preview shows tracks that could not be matched by metadata; their track-level records are skipped while aggregate listening totals are kept. Audio files, playback checkpoints, caches, and diagnostics are excluded. Explicit folder rules and exclusions may need adjusting on a different device.

Listening Insights retains daily history for up to 90 days. All-time totals keep accumulating after daily records age out. Existing installations start with the duration still recorded on the device; earlier discarded duration cannot be recovered. **Clear activity** clears daily history and daily track plays while keeping all-time totals, track play counts, and recently played tracks.

---

## Screenshots

<!-- Variables -->
[songs]: screenshots/songs.jpg "Songs"
[player]: screenshots/player.jpg "Player"
[queue]: screenshots/queue.jpg "Play Queue"
[lyrics]: screenshots/lyrics.jpg "Synced Lyrics"
[playlists]: screenshots/playlists.jpg "Playlists"
[search]: screenshots/search.jpg "Search"
[albums]: screenshots/albums.jpg "Albums"
[artists]: screenshots/artists.jpg "Artists"
[genres]: screenshots/genres.jpg "Genres"
[equalizer]: screenshots/equalizer.jpg "Equalizer"
[theme]: screenshots/theme.jpg "Themes"
[settings]: screenshots/settings.jpg "Settings"

| Songs | Player | Play Queue |
| :---: | :---: | :---: |
| ![Songs][songs] | ![Player][player] | ![Play Queue][queue] |

| Synced Lyrics | Playlists | Search |
| :---: | :---: | :---: |
| ![Synced Lyrics][lyrics] | ![Playlists][playlists] | ![Search][search] |

| Albums | Artists | Genres |
| :---: | :---: | :---: |
| ![Albums][albums] | ![Artists][artists] | ![Genres][genres] |

| Equalizer | Themes | Settings |
| :---: | :---: | :---: |
| ![Equalizer][equalizer] | ![Themes][theme] | ![Settings][settings] |

---

## Architecture

Meloplay uses a feature-first architecture with BLoC/Cubit state management and `get_it` dependency injection:

```text
lib/src/
├── core/
│   ├── constants/   # PlaybackConstants and shared thresholds
│   ├── di/          # get_it service locator
│   ├── extensions/  # SongModel & Duration/int helpers
│   ├── helpers/     # LRC parser, M3U helper, artwork color extractor, snackbars
│   ├── l10n/        # AppLocalizations & per-locale translations (en, ru, uz, es)
│   ├── media/       # Native Android MediaStore client, MediaLibraryIndex snapshot, AlbumGrouper, & models
│   ├── router/      # Type-safe AppRouter
│   ├── services/    # audio/ (MusicPlayer, JustAudioPlayer, PlaybackAccountingCoordinator, ListeningStatsTracker), storage/ (StorageMutationCoordinator, AppStorage, PlaylistDB, PlaylistCoverStorage, BackupService), LyricsResolver, OnlineLyricsService, UpdateCheckService
│   ├── shared/      # layout/, player/, sheets/, songs/ reusable Material 3 widgets & dialogs
│   └── theme/       # Design tokens (AppSpacing, AppRadius, AppSizing), AppThemeData, ThemeColors
└── features/
    ├── config/      # Settings, Themes, Player Appearance, App Icons, Equalizer, Scan & Folder Blacklist, LocaleCubit, ThemeBloc
    ├── home/        # Home dashboard, customizable Library tabs (Songs, Albums, Artists, Genres, Folders) & detail pages
    ├── player/      # Full-screen Player (4 layouts), Immersive Lyrics, Queue, PlayerBloc
    ├── playlists/   # Favorites, Recents, Most Played, Recently Added, Listening Insights, Smart Playlists, Playlist Details
    └── search/      # Dedicated SearchBloc, SearchRepository, and SearchPage with category filters & history
```

---

## Tech Stack

| Technology | Purpose |
| :--- | :--- |
| [audio_service](https://pub.dev/packages/audio_service) | Background audio service, media session, and notifications |
| [audio_session](https://pub.dev/packages/audio_session) | Audio focus and becoming-noisy handling |
| [just_audio](https://pub.dev/packages/just_audio) | Audio playback and Android equalizer pipeline |
| Native Android (`MediaLibraryPlugin.kt` & `MeloplayAppWidgetProvider.kt`) | Background-threaded `MediaStore` library/artwork queries, Scoped Storage delete, alternate launcher icons, and Material You Home Widget |
| [bloc](https://pub.dev/packages/bloc) / [flutter_bloc](https://pub.dev/packages/flutter_bloc) | Predictable state management |
| [get_it](https://pub.dev/packages/get_it) | Dependency injection |
| [hive](https://pub.dev/packages/hive) / [hive_flutter](https://pub.dev/packages/hive_flutter) | Fast local persistence for playlists, history, and preferences |
| [material_ui](https://pub.dev/packages/material_ui) | Material 3 UI components and theming |
| [dynamic_color](https://pub.dev/packages/dynamic_color) | Android 12+ Material You wallpaper dynamic color schemes |
| Bundled `Inter` (`assets/fonts/inter/`) | Offline-first Inter typography across Light, Dark, and AMOLED themes |
| [permission_handler](https://pub.dev/packages/permission_handler) | Android 13+ notification permission & App Settings prompt |
| [share_plus](https://pub.dev/packages/share_plus) | Sharing tracks, `.m3u` playlists, and JSON backups |
| [url_launcher](https://pub.dev/packages/url_launcher) | Opening external links |
| [device_info_plus](https://pub.dev/packages/device_info_plus) & [package_info_plus](https://pub.dev/packages/package_info_plus) | Android SDK version & app metadata |

---

## Getting Started

### Prerequisites

- **Flutter SDK** (Dart `>=3.14.0 <4.0.0`)
- **Android SDK / Android Studio** (Android-only)

### Setup & Commands

```sh
# 1. Clone the repository
git clone https://github.com/incrediblesy/Meloplay.git
cd Meloplay

# 2. Install dependencies
flutter pub get

# 3. Format, analyze & run unit/widget + Android JVM tests
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test
cd android && ./gradlew :app:testDebugUnitTest && cd ..

# 4. Run on a connected Android device or emulator
flutter run

# 5. Build local split APKs (debug-signed unless android/key.properties is configured)
flutter build apk --release --split-per-abi
```

Official releases published on [GitHub Releases](https://github.com/incrediblesy/Meloplay/releases) are built with `REQUIRE_RELEASE_SIGNING=true`, verified with `apksigner verify --print-certs`, and include `SHA256SUMS.txt`.

### Android Permissions

Meloplay declares only what is needed:
- `READ_MEDIA_AUDIO` (Android 13+) / `READ_EXTERNAL_STORAGE` (Android 12 and below) for scanning local music
- `WAKE_LOCK`, `FOREGROUND_SERVICE`, and `FOREGROUND_SERVICE_MEDIA_PLAYBACK` for background media playback
- `POST_NOTIFICATIONS` (Android 13+) for media playback notification controls
- `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` (optional troubleshooting only, accessible from **Settings → Background Playback** if an OEM aggressively kills audio playback; not required for normal playback)
- `INTERNET` (manifest permission; optional online features only — local playback works fully offline)

### Data & Privacy

- All playlists, favorites, play counts, cached lyrics, and settings are stored locally in Hive on your device. No analytics or telemetry are sent by default.
- When you open the Lyrics view for a track without local `.lrc` lyrics, Meloplay may query **LRCLIB** (`lrclib.net`) with the track's title, artist, album, and duration.
- Update checks query the GitHub Releases API (`api.github.com`) for `incrediblesy/Meloplay` and validate official HTTPS release URLs.
- Diagnostic logs in **Settings → Error Logs** are stored locally with a bounded size limit and redact local storage paths on export.

### Troubleshooting

- **Missing tracks / unmounted SD card**: Playlists retain saved track references when storage is temporarily unavailable; reconnecting storage restores them without losing order.
- **MP3 tag editing**: Embedded writes support standard ID3v2.3 and ID3v2.4 MP3 files using staged writes with audio SHA-256 verification and automatic backup/recovery. Unsynchronized, encrypted, compressed, or extended-header ID3 tags are rejected safely without modifying the file; non-MP3 formats update MediaStore metadata only.
- **Background playback stopped by OEM**: Open **Settings → Background Playback** to grant battery optimization exemption if your device's OEM battery manager pauses playback with the screen off.

---

## Author

Built by **Shokh** — [github.com/incrediblesy/Meloplay](https://github.com/incrediblesy/Meloplay)
