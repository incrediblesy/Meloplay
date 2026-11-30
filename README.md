# Meloplay

A clean, fast, offline-first local music player for Android built with Flutter and Material 3 (`material_ui`).

## Highlights

- **Smooth Audio Playback** — Powered by `just_audio` and `audio_service` with fade-in/fade-out transitions, gapless/queue playback, playback speed control, shuffle, repeat modes, and notification/lock-screen controls (with scoped-storage-safe album artwork caching).
- **Rich Library Browsing** — Browse by **Songs** (with *Jump Back In* and A–Z fast scrubber), **Albums**, **Artists**, **Genres**, **Folders**, and **Playlists**, plus multi-field sorting and live search across tracks, artists, albums, and genres.
- **Playlists & Collections** — Create, rename, and delete playlists; bulk-select songs; import and export `.m3u` playlists; and explore **Liked Songs**, **Recently Played**, and **Most Played** (with listening insights).
- **In-Player Queue & Metadata** — Reorderable **Up Next** bottom sheet, full queue management, and a detailed **Track Details** sheet.
- **Synced `.lrc` Lyrics** — Automatic sidecar `.lrc` loading with live line highlighting, plus manual `.lrc` paste/attach support.
- **5-Band Equalizer & Sleep Timer** — Built-in Android audio equalizer with presets and custom bands, plus a configurable sleep timer.
- **Material 3 Theming** — Light, Dark, System, and **Pure Black (AMOLED)** modes with selectable accent colors and dynamic artwork-tinted player accents.
- **Multi-Language Localization** — Full UI localization in **English**, **Русский**, **O‘zbekcha**, and **Español**.
- **Scan Filters & JSON Backup** — Filter out short audio clips or tiny voice notes, rescan media, and export/restore playlists, favorites, play counts, and settings as JSON.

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
│   ├── services/    # MusicPlayer, MeloplayAudioHandler, AppStorage, HiveBox, BackupService
│   ├── shared/      # Reusable Material 3 widgets, sheets, dialogs, and buttons
│   └── theme/       # Design tokens and ThemeColors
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
