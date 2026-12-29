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

- `PlaybackQueueOperations` serializes engine queue mutations; `JustAudioPlayer` publishes the resulting queue after `AudioPlayer` confirms success. `PlaybackCheckpoint` owns queue and resume-position persistence, and `PlaybackFocus` translates session events into requests to the command owner.
- `PlayerQueueCommands` handles confirmed batches and guarded queue undo through `MusicPlayer`. On engine failure during optimistic reorders, `PlayerBloc` reverts and resynchronizes from the authoritative engine snapshot.

## 2. Crash-Safe MP3 Tag Recovery
Embedded ID3v2.3/v2.4 tag writes in [`Id3TagEditor.kt`](../android/app/src/main/kotlin/com/sy/meloplay/metadata/Id3TagEditor.kt) follow a persistent journaled protocol serialized via `ioLock`:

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
`StorageMutationCoordinator` serializes repository, playlist, Hive preference, and backup writes. A callback can bypass the Hive write queue only while its own transaction is active.

Hive storage uses Hive Community Edition (`hive_ce` / `hive_ce_flutter`), retaining the existing box names, keys, and value serialization. Compatibility is guarded by fixtures produced by the previous Hive engine and reopened after a Hive CE write.

1. `BackupService` accepts only version 3 exported JSON. Legacy exported backups are unsupported. It validates every imported section, decodes artwork, and resolves file-local track references before starting restore mutations. The export builder runs under the same coordinator.
2. The local journal snapshots the affected Hive keys, the full playlist records and counter (including offline track IDs), and the previous launcher icon when it will change. It records new managed artwork paths before creating the files.
3. Writes and rollback run under the shared coordinator. The affected Hive boxes are flushed before the journal is cleared. Old unreferenced cover files are deleted after commit.
4. On failure or process restart, recovery restores the snapshot and removes uncommitted artwork. At startup only recovery dependencies are initialized until journal recovery succeeds; the localized retry screen keeps the normal app unmounted. The portable export schema is separate from Hive and from the local restore journal; changing it does not migrate or clear on-device data.

## 4. Playback Accounting, Lyrics Resolution & ReplayGain
- **Playback accounting**: `PlaybackAccountingCoordinator` routes `currentIndexStream`, `playingStream`, `processingStateStream`, and `positionStream` through one effective-playback predicate (`valid track && playing && ProcessingState.ready && !isLoadingSequence`) using monotonic `Stopwatch` elapsed time, stable per-queue-item `playbackInstanceToken` identity (immune to queue reorders), and DST-safe calendar-day attribution (`ListeningStatsTracker` with midnight splitting and 90-day retention). `SongRepository.recordQualifiedPlayAndActivity` rolls back partial `listeningStatsKey` writes if `playCountsKey` fails and deduplicates by `activityId`; failed deltas are retried independently of the active track and drained during shutdown (`flushAndDrain`).
- **Playback shutdown recovery**: After bounded drain retries, unacknowledged deltas are written to flushed, atomically renamed files in app-private storage independently of Hive. Startup replays those files with their original IDs after journal recovery and removes each only after persistence succeeds. Receipt pruning skips live and spooled retry IDs, even if this means temporarily exceeding the receipt limit. If both Hive and the fallback directory are unwritable, shutdown releases the audio resources, reports failure, and retains unsaved deltas in memory for another drain. Unjournaled deltas cannot survive process death if neither durable write completed.
- **Lyrics priority & privacy**: `features/lyrics/data/LyricsResolver` enforces user-override (`user_lyrics_override_<songId>`) → sidecar `.lrc` (bounded at 256 KiB) → embedded offline lyrics → local Hive cache (`custom_lyrics_<songId>`) → optional LRCLIB governed by `OnlineLyricsPolicy` (`off`, `manual` default, `automatic`).
- **ReplayGain**: Seek-based bounded container scan (`AudioMetadataReader`, 2 MiB read budget) across MP3/FLAC/OGG/M4A with Off / Track / Album modes, attenuation-only peak clipping protection (`[-18 dB, 0 dB]`, `scale * peak <= 1.0`), generation-guarded transitions, and bounded LRU cache (`256` entries).

## 5. Canonical Album Grouping, Smart Playlists & Appearance
- **Canonical album grouping**: `shared/media/library/AlbumGrouper` (cached inside `MediaLibrarySnapshot`) groups tracks consistently across Home (`RecentAlbumEntry.groupKey`), Library (`LibraryRepository`), and Search (`SearchRepository`) with `albumArtist` support, multi-disc & multi-disc-compilation unification under normalized album roots, distinct-edition isolation (different folders or years), and disc/track ordering via `sortAlbumTracks`.
- **Smart playlists & covers**: `SmartPlaylistEvaluator` deterministically evaluates validated AND/OR rule groups (`SmartPlaylistDefinition.isValidDefinition`) and fails closed on invalid/unknown schemas; `PlaylistCoverStorage` validates imported covers via structural checks, bounded `dart:ui` decode verification (`64×64`), canonical path containment, and atomic writes into persistent app storage.
- **Artwork colors & paths**: `ArtworkColorExtractor` uses bounded thumbnail decoding with Material Color Utilities quantization/scoring and a bounded, invalidatable color cache. Filesystem path operations use `package:path` contexts where platform-specific Windows/POSIX semantics matter; M3U paths remain interpreted as playlist data rather than host filesystem paths.
- **Themes & Player Appearance**: `features/appearance` owns `ThemeBloc`, Light/Dark/System/AMOLED, Material You, Follow Now Playing, Custom Seed, 4 player layouts (`classic`, `immersive`, `minimal`, `vinyl`), 3 list density levels (`compact`, `comfortable`, `spacious`), background intensity, and floating mini-player, with `ThemesPage`, `PlayerAppearancePage`, and `AppIconPicker`.

## 6. Current source ownership

The composition root is `lib/src/app/`: `bootstrap/` sequences recovery before normal providers, `di/service_locator.dart` owns singleton wiring, `navigation/` owns route construction, and `shell/home_page.dart` retains the tab state. `lib/main.dart` delegates to `app/bootstrap/app_bootstrap.dart`.

`core/` contains design-system widgets/theme, localization, diagnostics, platform adapters, shared storage primitives, preferences/contracts, and update checks. It is not the owner of feature repositories. `shared/` is the cross-feature layer: neutral MediaStore models and the canonical media gateway/index/grouping live in `shared/media/`; feature-agnostic shared widgets live in `shared/presentation/`, while feature-coupled app-wide widgets (mini-player, seek bar, song lists, sheets, collection scaffold) live in `app/widgets/`. There is no `core/shared/` tree.

### Dependency injection & contracts

`AppScope` (`shared/presentation/di/app_scope.dart`) is wired once by `MyApp` with an explicit allowlist resolver in `app/di/presentation_service_resolver.dart`. Presentation resolves only documented contracts/preferences through it, never `service_locator.dart` or `sl<...>()`:

- `AppPreferences` / `PreferenceKey` hide Hive keys and storage writes
- `LibraryCatalog`, `SongCatalog`, `PinnedPlaylistReader`, `LyricsResolverFactory`, and `ExclusiveMutationRunner` are presentation-facing contracts implemented by feature repositories/services
- `LibraryRepository`, `SongRepository`, `PlaylistDB`, and `StorageMutationCoordinator` implement those contracts

Architecture guardrails enforce these boundaries in CI.

### Design system & UI consistency

`core/design_system/` owns:

- canonical spacing/radius/sizing/stroke/line-height tokens and semantic `AppArtworkColors`
- `AppMotion` reduced-motion-aware durations
- shared `AppSurfaceCard`, `AppListTile`, `AppIconButton`, `AppStateViews`, `ImmersiveScaffold`, `ThemedScaffold`, and sheet helpers (`AppBottomSheet`, `AppSheetActions`, `AppSortSheet`)
- button/input/list/chip themes and canonical typography roles in `AppThemeData`

Sorting across songs and collections uses `showAppSortSheet`. Full-screen custom surfaces use `ImmersiveScaffold`; standard pages use `ThemedScaffold`; collection pages use `SmartCollectionScaffold`. Golden/consistency tests live under `test/src/core/design_system/`; stability practices live in `docs/STABILITY.md`.

Feature owners include `library/` (LibraryBloc, filter policy, scan, favorites, and media deletion), `playback/` (the authoritative `MusicPlayer` and player UI), `playlists/` (playlist UI, record queries, and recovery snapshots), `listening_history/` (recents, history aggregation, and insights), `lyrics/`, `metadata/`, `appearance/`, `equalizer/`, `backup/`, `settings/`, `home/`, and `search/`. `SongRepository` coordinates mutations spanning these feature boundaries; backup/recovery remains gated by app bootstrap.

### Library presentation

Album and artist grids use the available width and text scale to size square and circular artwork. Album grid and list action menus pass the same canonical group key used by album details. The Genres tab uses a lazy tonal grid and resolves tracks only when a collection action needs them.

Songs reads both sort field and direction from `LibraryState`. The toolbar gives count and duration their own lines. Fixed lists and song tiles share `SongRowMetrics`, and the alphabet jump uses the measured toolbar extent and a cached first occurrence per letter.

### Now Playing presentation

`showPlayerSheet.dart` opens one full-screen player route and guards against repeated opens. The shell, mini-player, and Now Playing share the existing `PlayerBloc`. Seek and lyric position listeners stay scoped to the widgets that consume position. Artwork, track details, and navigation do not depend on position ticks.

`layouts/` splits the artwork-first styles (Classic, Immersive, Vinyl) from Minimal while sharing header, transport, seek, and utility widgets. The player route owns a `CurrentTrackLyricsCache` keyed by track metadata, path, modification time, and online policy so the row, lyrics stage, and overflow actions reuse one resolved request.

The Up Next row derives its display from the current queue occurrence and repeat mode. When shuffle order is unknown it opens the same queue route without predicting a track.
