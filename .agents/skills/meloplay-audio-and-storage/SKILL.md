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
- Keep a single `AudioPlayer` instance managed through the `MusicPlayer` abstraction and `MeloplayAudioHandler` (`audio_service`) in `get_it`.
- Ensure `JustAudioPlayer` updates `_currentPlaylist`, the `just_audio` audio source, and persistent storage atomically so queue state never drifts out of sync.
- **Notification Artwork**: Android 10+ scoped storage restricts `content://media/external/audio/albumart/...` URIs in media notifications. Cache artwork bytes via `ArtworkMemoryCache` to a temp `Uri.file(...)` in `MeloplayAudioHandler` when updating `mediaItem`.
- Handle missing/deleted audio files or null `song.uri` gracefully without crashing playback, and close `StreamController`s / dispose `AudioPlayer` resources cleanly.

## 2. Permissions & Media Querying
- Handle Android storage/audio permissions (`READ_MEDIA_AUDIO` on Android 13+, `READ_EXTERNAL_STORAGE` on Android 12 and below) via `PermissionCubit` with an explicit retry and App Settings prompt rather than blocking `main()`.

## 3. Hive Storage & Backup
- Centralize all box names and keys in `HiveBox` (no magic string keys in features).
- Wrap raw Hive reads/writes behind `AppStorage` / `PlaylistDB` / repository methods with safe defaults and corrupt-data guards.
- Reconcile stored song IDs (favorites, recents, playlists, queue) against current device songs so deleted tracks are pruned cleanly.
- Keep `BackupService` JSON export/import in sync when adding new persisted preferences or playlist/play-count keys.

## 4. Verification
- Add or update unit tests mocking `MusicPlayer` / `AppStorage` / repositories to verify queue operations, persistence, and edge cases (empty queue, invalid index, error recovery).
