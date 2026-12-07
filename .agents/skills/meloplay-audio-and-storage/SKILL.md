---
name: meloplay-audio-and-storage
description: >-
  Guides safe audio playback, queue management, notification artwork caching,
  media permissions, and Hive local storage in Meloplay. Use when modifying
  MusicPlayer, JustAudioPlayer, MeloplayAudioHandler, AppStorage, PlaylistDB,
  BackupService, HiveBox, or media querying/deletion.
---

# Meloplay Audio & Storage Conventions

## 1. Audio Playback, Queue & Notifications
- Keep a single `AudioPlayer` instance managed through the `MusicPlayer` abstraction (`services/audio/music_player.dart`), `JustAudioPlayer`, `JustAudioEqualizerController`, `PlayCountTracker`, and `MeloplayAudioHandler` (`audio_service`) in `get_it`.
- Ensure `JustAudioPlayer` updates `_currentPlaylist`, the `just_audio` audio source, and persistent storage atomically so queue state never drifts out of sync.
- **Notification Artwork & R8**: Android 10+ scoped storage restricts `content://media/external/audio/albumart/...` URIs in media notifications. Cache artwork bytes via `ArtworkMemoryCache` to a temp `Uri.file(...)` in `MeloplayAudioHandler`, and keep notification drawable resources protected in `android/app/src/main/res/raw/keep.xml`.
- **Equalizer when idle**: `EqualizerCubit` must fall back to persisted 5-band gains with timeout guards when `AndroidEqualizer.parameters` has no active audio session yet, and auto-restore on track load.
- Handle missing/deleted audio files or null `song.uri` gracefully without crashing playback, and close `StreamController`s / dispose `AudioPlayer` resources cleanly.

## 2. Native MediaStore, Home Widget, Deletion & Online Lyrics
- **Native MediaStore engine**: Query songs, albums, artists, genres, and artwork through `lib/src/core/media/media_library.dart` backed by `MediaLibraryPlugin.kt` (`com.sy.meloplay/media_library`). Keep all `ContentResolver` queries and `loadThumbnail` calls on its background `ExecutorService` thread pool (never on the Android main thread).
- **Home Screen Widget**: Push state updates from `MeloplayAudioHandler` over `com.sy.meloplay/widget` (`MeloplayAppWidgetProvider.kt`), using `partiallyUpdateAppWidget` for Play/Pause-only updates to avoid artwork flicker, and protect widget layouts/drawables in `keep.xml`.
- Handle Android storage/audio permissions (`READ_MEDIA_AUDIO` on Android 13+, `READ_EXTERNAL_STORAGE` on Android 12 and below) via `PermissionCubit` with an explicit retry and App Settings prompt rather than blocking `main()`.
- **Scoped Storage deletion**: Delete tracks through the `com.sy.meloplay/media_store` `MethodChannel` in `MainActivity.kt` (`MediaStore.createDeleteRequest` on API 30+, `RecoverableSecurityException` on API 29, direct delete on <= 28) and await real completion before refreshing UI.
- **Online lyrics caching**: `OnlineLyricsService` fetches LRCLIB lyrics using `dart:io` `HttpClient` (closing clients in `finally`) and caches synced/plain/instrumental results in Hive (`custom_lyrics_<songId>`) for offline reuse.

## 3. Hive Storage & Backup
- Centralize all box names and keys in `HiveBox` (no magic string keys in features).
- Wrap raw Hive reads/writes behind `AppStorage` / `PlaylistDB` / repository methods with safe defaults and corrupt-data guards.
- Reconcile stored song IDs (favorites, recents, playlists, queue) against current device songs so deleted tracks are pruned cleanly.
- Keep `HiveBox.backupPreferenceKeys` and `BackupService.allowedSettingsKeys` in sync when adding new persisted preferences; preserve backup `version` validation, atomic rollback on restore failure, and cross-device metadata remapping.
- Keep `PlaylistDB.getPlaylistSongs` returning tracks in saved `songIds` order.

## 4. Verification
- Add or update unit tests mocking `MusicPlayer` / `AppStorage` / repositories to verify queue operations, persistence, and edge cases (empty queue, invalid index, error recovery).
