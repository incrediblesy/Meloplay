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
`StorageMutationCoordinator` uses a FIFO queue with per-coordinator `Zone` re-entrancy guards so independent concurrent callers queue cleanly while true re-entrant calls fail fast with `StateError`. It is shared across `SongRepository`, `PlaylistDB`, and `BackupService` via `service_locator.dart`:
1. `BackupService.restoreFromJson` parses, validates (including strict `SmartPlaylistDefinition` schema validation), and resolves cross-device track identities before acquiring the exclusive coordinator boundary.
2. Complete raw playlist records (`PlaylistDB.exportRawSnapshotUnlocked`: stable IDs, counter, smart rules, descriptions, pin order, artwork paths, and raw track IDs including unavailable/offline tracks) and affected storage keys are snapshotted into `HiveBox.pendingRestoreJournalKey` (v2 journal).
3. Inside a transaction, callers use explicit `*Unlocked` `PlaylistDB` helpers (`removeSongFromAllPlaylistsUnlocked`, `deletePlaylistUnlocked(..., deleteCover: false)`, etc.) to prevent nested coordinator re-entrancy.
4. On commit, the journal is cleared first and deferred unreferenced cover cleanup runs afterward via `PlaylistCoverStorage.deleteIfUnreferenced` (enforcing canonical path containment and rejecting symlinks/traversal). On error or process restart, `BackupService.recoverPendingRestore()` restores the pre-restore snapshot losslessly without deleting pre-existing artwork files.

## 4. Playback Accounting, Lyrics Resolution & ReplayGain
- **Playback accounting**: `PlaybackAccountingCoordinator` routes `currentIndexStream`, `playingStream`, `processingStateStream`, and `positionStream` through one effective-playback predicate (`valid track && playing && ProcessingState.ready && !isLoadingSequence`) using monotonic `Stopwatch` elapsed time, stable per-queue-item `playbackInstanceToken` identity (immune to queue reorders), and DST-safe calendar-day attribution (`ListeningStatsTracker` with midnight splitting and 90-day retention). `SongRepository.recordQualifiedPlayAndActivity` rolls back partial `listeningStatsKey` writes if `playCountsKey` fails and deduplicates by `activityId`; failed deltas are retried independently of the active track and drained during shutdown (`flushAndDrain`).
- **Lyrics priority & privacy**: `LyricsResolver` enforces user-override (`user_lyrics_override_<songId>`) → sidecar `.lrc` (bounded at 256 KiB) → embedded offline lyrics → local Hive cache (`custom_lyrics_<songId>`) → optional LRCLIB governed by `OnlineLyricsPolicy` (`off`, `manual` default, `automatic`).
- **ReplayGain**: Seek-based bounded container scan (`AudioMetadataReader`, 2 MiB read budget) across MP3/FLAC/OGG/M4A with Off / Track / Album modes, attenuation-only peak clipping protection (`[-18 dB, 0 dB]`, `scale * peak <= 1.0`), generation-guarded transitions, and bounded LRU cache (`256` entries).

## 5. Canonical Album Grouping, Smart Playlists & Appearance
- **Canonical album grouping**: `AlbumGrouper` (cached inside `MediaLibrarySnapshot`) groups tracks consistently across Home (`RecentAlbumEntry.groupKey`), Library (`HomeRepository`), and Search (`SearchRepository`) with `albumArtist` support, multi-disc & multi-disc-compilation unification under normalized album roots, distinct-edition isolation (different folders or years), and disc/track ordering via `sortAlbumTracks`.
- **Smart playlists & covers**: `SmartPlaylistEvaluator` deterministically evaluates validated AND/OR rule groups (`SmartPlaylistDefinition.isValidDefinition`) and fails closed on invalid/unknown schemas; `PlaylistCoverStorage` validates imported covers via structural checks, bounded `dart:ui` decode verification (`64×64`), canonical path containment, and atomic writes into persistent app storage.
- **Themes & Player Appearance**: `ThemeBloc` manages Light/Dark/System/AMOLED, Material You, Follow Now Playing, Custom Seed, 4 player layouts (`classic`, `immersive`, `minimal`, `vinyl`), 3 list density levels (`compact`, `comfortable`, `spacious`), background intensity, and floating mini-player, separated cleanly into `ThemesPage`, `PlayerAppearancePage`, and `AppIconPicker`.
