---
name: meloplay-audio-and-storage
description: >-
  Guides safe audio playback, queue management, notification artwork caching,
  media permissions, and Hive local storage in Meloplay. Use when modifying
  MusicPlayer, JustAudioPlayer, MeloplayAudioHandler, AppStorage, PlaylistDB,
  BackupService, HiveBox, or media querying/deletion.
---

# Meloplay Audio & Storage Conventions

## 1. Audio Playback, Coordinator & Notifications
- Keep a single `AudioPlayer` instance managed through the `MusicPlayer` abstraction (`services/audio/music_player.dart`), `JustAudioPlayer`, `JustAudioEqualizerController`, `PlayCountTracker`, and `MeloplayAudioHandler` (`audio_service`) in `get_it`.
- **Single command owner**: `MeloplayAudioHandler` delegates `play`, `pause`, `stop`, `seek`, `skipToNext`, `skipToPrevious`, `skipToQueueItem`, repeat, and shuffle commands through `JustAudioPlayer` so fades, interruption flags, and persistence stay consistent across UI, notification, lock screen, headset, and Home Widget.
- **Focus, ducking & checkpointing**: Ducking must be relative (`(_targetVolume * 0.3).clamp(0.0, _targetVolume)`) so quiet volume is never raised. Becoming-noisy (headphone disconnect) and manual pause must clear `_resumeAfterInterruption`. Checkpoint playback position + `lastPlayedTrackIdKey` on track transitions, pause, stop, and every 30s during active playback (clamped and validated by track ID on restore).
- **Notification Artwork & R8**: Cache artwork bytes via `ArtworkMemoryCache` (generation-guarded, 24 MiB byte budget, 30s expiring negative cache) to bounded temp `Uri.file(...)` files (`<= 20` files) in `MeloplayAudioHandler`, and protect notification/widget drawables in `android/app/src/main/res/raw/keep.xml`.
- **Equalizer when idle**: `EqualizerCubit` falls back to persisted 5-band gains with timeout guards when `AndroidEqualizer.parameters` has no active audio session yet, and auto-restores on track load.
- Never `await _player.play()` as a completion gate; handle `ProcessingState.completed` explicitly.

## 2. Native MediaStore, Safe Tag Editing, Deletion & Online Services
- **Native MediaStore engine**: Query songs, albums, artists, genres, and artwork through `lib/src/core/media/media_library.dart` backed by `MediaLibraryPlugin.kt` (`com.sy.meloplay/media_library`). Keep `ContentResolver` queries, `loadThumbnail`, and `MainActivity.kt` file-picker reads on background `ExecutorService` threads (never on the Android main thread, and never using API-33-only `InputStream.readNBytes`).
- **Scoped Storage deletion**: Delete tracks through `MediaLibrary.deleteSong` over `com.sy.meloplay/media_library` (`MediaLibraryPlugin.kt`: `MediaStore.createDeleteRequest` on API 30+, `RecoverableSecurityException` on API 29, direct delete on <= 28). On Android, never fall back to raw `File.delete()` on `MissingPluginException`; remove app references only after confirmed deletion.
- **Safe staged MP3 tag editing**: `Id3TagEditor.kt` (`Mp3TagPatcher`) streams the audio payload into a staged temp file, preserves ID3v2.3/v2.4 version and supported unrelated frames (including `APIC`), rejects malformed/unsynchronized/extended-header/flagged frames without touching the original, retains a verified backup before writing to the authorized URI, verifies post-write audio SHA-256 (restoring from backup on mismatch), and returns a typed `TagUpdateResult` (`embedded_written`, `mediastore_only`, `unsupported`, `permission_denied`, `failed`).
- **Home Screen Widget**: Push updates over `com.sy.meloplay/widget` (`MeloplayAppWidgetProvider.kt`) with `partiallyUpdateAppWidget` for Play/Pause-only updates.
- **Online lyrics & updates**: `OnlineLyricsService` caches LRCLIB results in Hive (`custom_lyrics_<songId>`). `UpdateCheckService` bounds HTTP response size (512 KiB), validates HTTPS + official GitHub release hosts, and selects the best matching ABI APK.

## 3. Hive Storage, Side-Effect-Free Reads & Backup
- Centralize all box names and keys in `HiveBox`.
- **Never prune unavailable tracks on read**: `PlaylistDB.getPlaylistSongs` / `getPlaylistAvailability` are strictly side-effect free and preserve saved order and unavailable IDs across unmounted storage, scan filters, or transient permission issues. `PlaylistDB.getPlaylists` enumerates stored `int` keys directly instead of scanning historical counters.
- **Safe Backup Restore**: Keep `HiveBox.backupPreferenceKeys` and `BackupService.allowedSettingsKeys` in sync. `BackupService` validates backup size, version, collection bounds, and per-key setting types/ranges (`sanitizeSettings`), supports `previewFromJson` and `BackupRestoreMode.merge` (default) vs `replace`, refuses to fall back to colliding raw IDs on cross-device mismatches, and uses compensating rollback on write failure (not an ACID transaction).

## 4. Verification
- Run unit tests for `PlayCountTracker`, `PlaylistDB`, `BackupService`, `SongRepository`, `UpdateCheckService`, `ErrorLogger`, and Kotlin JVM tests (`./gradlew :app:testDebugUnitTest`) for `Mp3TagPatcher`.
