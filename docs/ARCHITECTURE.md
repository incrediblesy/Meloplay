# Meloplay Architecture

## 1. Playback Command & State Flow
All playback entry points (UI, notification, lock screen, headset/Bluetooth buttons, home widget, sleep timer, and audio-focus events) converge on a single authoritative coordinator (`JustAudioPlayer` implementing `MusicPlayer`):

```mermaid
flowchart LR
    UI["PlayerBloc / UI"] --> MP["JustAudioPlayer (MusicPlayer)"]
    Notif["MeloplayAudioHandler (Notification / Lock Screen / Widget)"] --> MP
    Focus["AudioSession (Focus / Becoming Noisy)"] --> MP
    MP --> Queue["Serialized Queue Chain + Load Generation"]
    Queue --> Exo["just_audio / ExoPlayer + AndroidEqualizer"]
    MP --> RG["ReplayGain Scale + Relative Ducking"]
    RG --> Exo
    Exo --> Streams["Authoritative Streams (queue, index, playing, position)"]
    Streams --> UI
    Streams --> Notif
```

- Queue mutations (`load`, `addToQueue`, `addToQueueNext`, `removeFromQueue`, `removeSongById`, `moveInQueue`, `clearQueue`) are serialized via `_runSerializedQueueOp` and commit observable queue state only after `AudioPlayer` confirms success.
- On engine failure during optimistic UI reorders, `PlayerBloc` reverts and resynchronizes from `_player.queue` and `_player.currentSongIndex`.

## 2. Crash-Safe MP3 Tag Recovery
Embedded ID3v2.3/v2.4 tag writes in `android/app/src/main/kotlin/com/sy/meloplay/Id3TagEditor.kt` follow a persistent journaled protocol serialized via `ioLock`:

```mermaid
flowchart TD
    Start["Tag Edit Request (MP3)"] --> Backup["1. Copy source to noBackupFilesDir/tag_recovery + SHA-256"]
    Backup --> Stage["2. Validate & stage patched MP3 (preserve APIC/frames)"]
    Stage --> Journal["3. Write & fsync TagRecoveryJournal"]
    Journal --> Write["4. Stream staged bytes to authorized MediaStore URI"]
    Write --> Verify["5. Verify full-file SHA-256 + audio-payload SHA-256"]
    Verify -->|Match| Clean["6. Delete journal & backup; sync MediaStore"]
    Verify -->|Mismatch / Crash| Restore["Restore backup -> re-verify full-file SHA-256 -> keep journal if restore fails"]
```

- On every app launch, `MainActivity.onCreate` runs `Id3TagEditor.recoverPendingWrites(applicationContext)` on a background executor to reconcile any incomplete transactions left by a crash.

## 3. Durable Backup Restore Transaction
`BackupService` validates schema version, byte/collection bounds, and per-key setting types (`sanitizeSettings`) before mutating Hive:
1. Pre-restore storage keys and existing playlists are snapshotted into `HiveBox.pendingRestoreJournalKey`.
2. `Merge` unions favorites, takes max play counts, and imports non-conflicting playlists; `Replace` replaces favorites, play counts (including empty incoming values), and playlists.
3. On completion, the journal is cleared. On error or process restart (`main.dart` calls `BackupService.recoverPendingRestore()`), the pre-restore snapshot is restored idempotently.

## 4. Lyrics Resolution & ReplayGain
- **Lyrics priority**: sidecar `.lrc` → embedded offline lyrics (MP3 `USLT`/`SYLT`, FLAC/OGG Vorbis comments, M4A `©lyr`) → local Hive cache → optional LRCLIB.
- **ReplayGain**: read-only bounded header scan across MP3/FLAC/OGG/M4A with Off / Track / Album modes and attenuation-only peak clipping protection (`[-18 dB, 0 dB]`, `scale * peak <= 1.0`).
