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

## 3. Shared Mutation Coordination & Durable Backup Restore
`StorageMutationCoordinator` serializes all `SongRepository` writes (favorites, recents, play counts, daily listening stats, deletions) and `BackupService` restore/export/recovery transactions under one application-scoped FIFO boundary:
1. `BackupService.restoreFromJson` parses, validates, and resolves cross-device track identities before acquiring the exclusive coordinator boundary.
2. Pre-restore storage keys and existing playlists (including description, pin state, and smart rules) are snapshotted into `HiveBox.pendingRestoreJournalKey`.
3. `Merge` unions favorites, takes max play counts, and imports non-conflicting playlists; `Replace` replaces favorites, play counts (including empty incoming values), and playlists.
4. On completion, the journal is cleared and `SongRepository.notifyExternalDataChanged()` broadcasts a coherent refresh. On error or process restart (`main.dart` calls `BackupService.recoverPendingRestore()`), the pre-restore snapshot is restored idempotently.

## 4. Playback Accounting, Lyrics Resolution & ReplayGain
- **Playback accounting**: `PlaybackAccountingCoordinator` routes `currentIndexStream`, `playingStream`, `processingStateStream`, and `positionStream` through one effective-playback predicate (`valid track && playing && ProcessingState.ready && !isLoadingSequence`) using monotonic `Stopwatch` elapsed time and DST-safe calendar-day attribution (`ListeningStatsTracker` with midnight splitting and 90-day retention).
- **Lyrics priority & privacy**: `LyricsResolver` enforces user-override (`user_lyrics_override_<songId>`) → sidecar `.lrc` (bounded at 256 KiB) → embedded offline lyrics → local Hive cache (`custom_lyrics_<songId>`) → optional LRCLIB governed by `OnlineLyricsPolicy` (`off`, `manual` default, `automatic`).
- **ReplayGain**: Seek-based bounded container scan (`AudioMetadataReader`, 2 MiB read budget) across MP3/FLAC/OGG/M4A with Off / Track / Album modes, attenuation-only peak clipping protection (`[-18 dB, 0 dB]`, `scale * peak <= 1.0`), generation-guarded transitions, and bounded LRU cache (`256` entries).

## 5. Smart Playlists & Theme Studio
- **Smart playlists**: `SmartPlaylistEvaluator` deterministically evaluates versioned AND/OR rule groups (`SmartPlaylistDefinition`) against the live `HomeBloc` library snapshot; unknown future rule schemas fail closed to an empty list.
- **Theme Studio**: `ThemeBloc` manages Light/Dark/System/AMOLED, Material You, Follow Now Playing, Custom Seed, 4 player layouts (`classic`, `immersive`, `minimal`, `vinyl`), 3 density levels (`compact`, `comfortable`, `spacious`), and visual style presets.
