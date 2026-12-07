# Meloplay

A clean, fast, offline-first local music player for Android built with Flutter and Material 3 (`material_ui`).

## Highlights

- **Smooth Audio Playback & Revamped Player** — Powered by `just_audio` and `audio_service` with fade-in/fade-out transitions, gapless/queue playback, interactive finger-linked mini-player swipe-to-expand container transform, live horizontal swipe-to-skip artwork, audio quality badge (`FLAC • 1024 kbps`), tap-to-open Album/Artist, SeekBar `H:MM:SS` & remaining-time toggle, playback speed control, shuffle, repeat modes, unrestricted background playback prompt (Android 12–16), and monochrome notification/lock-screen controls.
- **Native Android MediaStore & ID3 Tag Engine** — Zero third-party query plugins: custom background-threaded Kotlin `MediaLibraryPlugin` & `Id3TagEditor` querying `MediaStore.Audio.*` (including `year`, `bitrate`, `mimeType`, `albumArtist`, `discNumber`), full-screen MP3 ID3v2.3 tag editing (preserving embedded artwork with Scoped Storage write requests), `ContentResolver.loadThumbnail`, native `ACTION_OPEN_DOCUMENT` file picker, Scoped Storage track deletion, and live `ContentObserver` auto-refresh on Android 7–16.
- **Rich Library Browsing & Unified Collection Headers** — Browse **Songs** (adaptive 2-column layout on wide screens, A–Z fast scrubber, active sort pill with direction), **Albums** (multi-disc aware sorting & disc badges) & **Artists** (persisted Grid ↔ List toggle & sorting), **Genres**, **Folders** (artwork thumbnails & persisted sorting), and **Playlists**, plus **Search** (respecting scan filters & folder blacklist) with category filter pills & recent search history, in-list filtering on large collections, pinned/floating bulk multi-select (**Play Next / Queue / Playlist / Share / Delete**), tap-active-tab scroll-to-top, and palette-tinted ambient collapsing headers across every collection screen.
- **Playlists & Smart Collections** — Create, rename, and delete playlists; save the current queue as a playlist in one tap; import/export `.m3u` & `.m3u8` playlists via the native Android file picker; and explore **Liked Songs**, **Recently Played**, **Most Played** (with active-listen play tracking & play-count-weighted listening insights), and **Recently Added**.
- **Material You Home Screen Widget** — Compact 4×1 / 4×2 home screen widget with dynamic Material You theming, rounded artwork, and instant media-button playback controls that work even when the app is backgrounded.
- **In-Player Queue & Metadata** — Flicker-free reorderable **Up Next** bottom sheet (auto-scrolling to the active track) with one-tap Save as Playlist, full queue management with in-queue search, a detailed **Track Details** sheet, and an **Edit Tags** page.
- **Immersive Synced & Online Lyrics** — In-player lyrics view over the ambient artwork gradient with live line highlighting, tap-to-seek, ±0.5s timing offset adjustment, manual-scroll cooldown with "Back to current line", offline-first `.lrc` sidecar + Hive caching, and automatic **LRCLIB** online lyrics lookup (synced, plain, and instrumental).
- **5-Band Equalizer & Sleep Timer** — Built-in Android audio equalizer with presets, named custom EQ presets, live glowing dock state, custom bands (including idle-state persistence), and a sleep timer with live countdown, quick `+5/+10 min` extend, **End of track**, and duration presets.
- **Material 3, Material You & Alternate App Icons** — Light, Dark, System, **Pure Black (AMOLED)**, and **Material You** wallpaper dynamic colors (`dynamic_color`), locally bundled `Inter` typography (zero cold-start font fetches), vector adaptive icons (with Android 13+ monochrome themed icon), and switchable alternate launcher icons (**Violet**, **Midnight**, **Emerald**, **Sunset**).
- **High-Refresh-Rate Performance** — Android 90/120Hz display mode support, concurrency-throttled LRU artwork caching, persistent tab state (`IndexedStack` + `AutomaticKeepAliveClientMixin`), and `InheritedModel`-based `CurrentSongScope` for jank-free scrolling.
- **Multi-Language Localization, Diagnostics & In-App Updates** — Full UI localization in **English**, **Русский**, **O‘zbekcha**, and **Español** (verified by automated key-parity and hardcoded-string tests), built-in Error Logs viewer/exporter, and GitHub Releases in-app update checks.
- **Scan Filters, Folder Blacklist & JSON Backup** — Filter out short clips, small files, or noisy folders (e.g., WhatsApp Audio, Voice Recorder), rescan media, and export/restore playlists, favorites, play counts, excluded folders, equalizer presets, library view/sort preferences, locale, and theme settings as JSON via the native file picker.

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
│   ├── media/       # Native Android MediaStore client & models (MediaLibraryPlugin.kt)
│   ├── router/      # Type-safe AppRouter
│   ├── services/    # audio/ (MusicPlayer, JustAudioPlayer, AudioHandler, PlayCountTracker), storage/ (AppStorage, PlaylistDB, BackupService), OnlineLyricsService, UpdateCheckService
│   ├── shared/      # layout/, player/, sheets/, songs/ reusable Material 3 widgets & dialogs
│   └── theme/       # Design tokens (AppSpacing, AppRadius, AppSizing), AppThemeData, ThemeColors
└── features/
    ├── config/      # Settings, Themes & App Icons, Equalizer, Scan & Folder Blacklist, LocaleCubit, ThemeBloc
    ├── home/        # Home, Library tabs (Songs, Albums, Artists, Genres, Folders, Playlists) & detail pages
    ├── player/      # Full-screen Player, Immersive Lyrics, Queue, PlayerBloc
    ├── playlists/   # Favorites, Recents, Most Played, Recently Added, Playlist Details, Manage Playlist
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

# 3. Run static analysis & unit/widget tests
flutter analyze
flutter test

# 4. Run on a connected Android device or emulator
flutter run

# 5. Build a release APK
flutter build apk --release
```

### Android Permissions

Meloplay requests only what is needed:
- `READ_MEDIA_AUDIO` (Android 13+) / `READ_EXTERNAL_STORAGE` (Android 12 and below) for scanning local music
- `WAKE_LOCK`, `FOREGROUND_SERVICE`, and `FOREGROUND_SERVICE_MEDIA_PLAYBACK` for background playback
- `POST_NOTIFICATIONS` (Android 13+) for media playback notification controls
- `INTERNET` (optional) for LRCLIB online lyrics lookup and GitHub Releases update checks

---

## Author

Built by **Shokh** — [github.com/incrediblesy/Meloplay](https://github.com/incrediblesy/Meloplay)
