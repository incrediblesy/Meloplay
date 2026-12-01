# Meloplay

A clean, fast, offline-first local music player for Android built with Flutter and Material 3 (`material_ui`).

## Highlights

- **Smooth Audio Playback** — Powered by `just_audio` and `audio_service` with fade-in/fade-out transitions, gapless/queue playback, playback speed control, shuffle, repeat modes, and notification/lock-screen controls (with scoped-storage-safe album artwork caching and Android Scoped Storage track deletion).
- **Rich Library Browsing** — Browse by **Songs** (with A–Z fast scrubber and inline Play All / Shuffle / Sort controls), **Albums** (track-numbered & ordered), **Artists**, **Genres**, **Folders**, and **Playlists**, plus multi-field sorting and live search across tracks, artists, albums, and genres.
- **Playlists & Collections** — Create, rename, and delete playlists; bulk-select songs via long-press; import and export `.m3u` playlists; and explore **Liked Songs**, **Recently Played**, and **Most Played** (with play-count-weighted listening insights).
- **In-Player Queue & Metadata** — Flicker-free reorderable **Up Next** bottom sheet, full queue management, and a detailed **Track Details** sheet.
- **Immersive Synced & Online Lyrics** — In-player lyrics view over the ambient artwork gradient with live line highlighting, tap-to-seek, offline-first `.lrc` sidecar + Hive caching, and automatic **LRCLIB** online lyrics lookup (synced, plain, and instrumental).
- **5-Band Equalizer & Sleep Timer** — Built-in Android audio equalizer with presets, custom bands (including idle-state persistence), and a configurable sleep timer.
- **Material 3 & Material You Theming** — Light, Dark, System, **Pure Black (AMOLED)**, and **Material You** wallpaper dynamic colors (`dynamic_color`) with `Inter` typography, dynamic artwork-tinted mini player & player glow, and responsive portrait/landscape layouts.
- **High-Refresh-Rate Performance** — Android 90/120Hz display mode support, concurrency-throttled LRU artwork caching, and `InheritedModel`-based `CurrentSongScope` for jank-free scrolling.
- **Multi-Language Localization** — Full UI localization in **English**, **Русский**, **O‘zbekcha**, and **Español**.
- **Scan Filters & JSON Backup** — Filter out short audio clips or tiny voice notes, rescan media, and export/restore playlists, favorites, play counts, equalizer, locale, and theme settings as JSON.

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
│   ├── di/          # get_it service locator
│   ├── extensions/  # SongModel & Duration/int helpers
│   ├── helpers/     # LRC parser, M3U helper, artwork color extractor, snackbars
│   ├── l10n/        # AppLocalizations (en, ru, uz, es)
│   ├── router/      # Type-safe AppRouter
│   ├── services/    # MusicPlayer, MeloplayAudioHandler, OnlineLyricsService, AppStorage, HiveBox, BackupService
│   ├── shared/      # Reusable Material 3 widgets, CurrentSongScope, sheets, dialogs, and buttons
│   └── theme/       # Design tokens (AppSpacing, AppRadius, AppSizing), AppThemeData, ThemeColors
└── features/
    ├── config/      # Settings, Themes, Equalizer, Scan Filters, LocaleCubit, ThemeBloc
    ├── home/        # Home, Search, Library tabs (Songs, Albums, Artists, Genres, Folders, Playlists)
    ├── player/      # Full-screen Player, Queue, PlayerBloc
    └── playlists/   # Favorites, Recents, Most Played, Playlist Details, Manage Playlist
```

---

## Tech Stack

| Package | Purpose |
| :--- | :--- |
| [audio_service](https://pub.dev/packages/audio_service) | Background audio service, media session, and notifications |
| [audio_session](https://pub.dev/packages/audio_session) | Audio focus and becoming-noisy handling |
| [just_audio](https://pub.dev/packages/just_audio) | Audio playback and Android equalizer pipeline |
| [on_audio_query](https://github.com/rozpo/on_audio_query) | Local MediaStore queries for songs, albums, artists, and genres |
| [bloc](https://pub.dev/packages/bloc) / [flutter_bloc](https://pub.dev/packages/flutter_bloc) | Predictable state management |
| [get_it](https://pub.dev/packages/get_it) | Dependency injection |
| [hive](https://pub.dev/packages/hive) / [hive_flutter](https://pub.dev/packages/hive_flutter) | Fast local persistence for playlists, history, and preferences |
| [material_ui](https://pub.dev/packages/material_ui) | Material 3 UI components and theming |
| [dynamic_color](https://pub.dev/packages/dynamic_color) | Android 12+ Material You wallpaper dynamic color schemes |
| [google_fonts](https://pub.dev/packages/google_fonts) | Inter typography across Light, Dark, and AMOLED themes |
| [permission_handler](https://pub.dev/packages/permission_handler) | Runtime audio/storage permissions |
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

Meloplay requests only what is needed for local audio playback:
- `READ_MEDIA_AUDIO` (Android 13+) / `READ_EXTERNAL_STORAGE` (Android 12 and below)
- `WAKE_LOCK`, `FOREGROUND_SERVICE`, and `FOREGROUND_SERVICE_MEDIA_PLAYBACK` for background playback

---

## Author

Built by **Shokh** — [github.com/incrediblesy/Meloplay](https://github.com/incrediblesy/Meloplay)
