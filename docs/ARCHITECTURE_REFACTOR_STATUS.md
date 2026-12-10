# Architecture Refactor Status

This is the implementation ledger for the A00–A18 refactor. It describes the
current checkout, not the aspirational target tree. Status values follow the
refactor specification.

| Task | Status | Evidence / remaining work |
|---|---|---|
| A00 Baseline and characterization | ALREADY VERIFIED | Starting checkout recorded as `main` / `0a559b78ade0fab7ebe8fa4ec428b0f46e093dc4`; existing UI and dependency edits were dirty. Prior full verification evidence is captured in the task handoff. |
| A01 Approved dependencies | ALREADY VERIFIED | Hive CE fixture test, `path` adoption, MCU artwork-color extraction/cache, dependency resolution and prior Android build evidence predate this migration. Latest `flutter pub get` succeeded. Device upgrade verification remains pending. |
| A02 Composition root and guardrails | VERIFIED | App bootstrap/DI/router/shell moved to `lib/src/app/`; `main.dart` delegates to bootstrap. Guardrails cover app imports from data/engine, media model/library and core storage paths. DI/recovery retry and route tests pass. |
| A03 Home and Library ownership | VERIFIED | Library BLoC/repository/filter policy, browse/detail pages, scan, playlists tab, and metadata editor have feature owners. Search uses the shared filter policy. Home/tab/search/router tests pass. |
| A04 Home dashboard decomposition | VERIFIED | Customization and presentation sections are extracted; `HomeDashboardCubit` owns optional highlight loading, stats subscription, period selection, and section-order resolution. `home_tab_view.dart` is about 231 lines and composes library state with the ordered widgets. Cubit, activity-panel, and tab-retention tests pass. |
| A05 Media gateway and shared presentation | VERIFIED | Neutral media models, canonical gateway/index/grouping, artwork, and reusable media UI live in `shared/media/`. Album and artist views use `CollectionBrowseLayout` and feature-owned card/list renderers. The library song header is separate from scroll and selection coordination. |
| A06 Audio façade and queue decomposition | VERIFIED | `AudioSourceMapper`, `ReplayGainCoordinator`, `PlaybackQueueOperations`, `PlaybackCheckpoint`, and `PlaybackFocus` own source mapping, gain, serialization, persistence, and session-event handling. `JustAudioPlayer` owns engine commands and publishes the committed queue. |
| A07 Playback BLoC and presentation | VERIFIED | `PlayerQueueCommands` handles confirmed batches and guarded undo; `PlayerBloc` owns UI state and resynchronization. `PlayerLayout` composes portrait/landscape controls and the existing `PlayerArtworkStage`. Portrait and landscape were smoke-checked on the emulator. |
| A08 Metadata parser modules | VERIFIED | Bounded seekable byte sources/read budget and public lyrics/ReplayGain models have dedicated modules. ID3 frame parsing, FLAC/Vorbis/Opus comments, and bounded M4A/MP4 parsing/traversal are owned by `Id3MetadataParser`, `VorbisCommentParser`, and `Mp4MetadataParser`; the reader keeps format dispatch and bounded ID3/FLAC traversal. |
| A09 Native Kotlin organization | VERIFIED | Kotlin sources grouped into `media`, `metadata`, and `widget` packages; manifest, test package, `MainActivity`, and resource imports updated without changing application ID or channel names. `:app:testDebugUnitTest` and debug APK build pass. |
| A10 History, favorites and deletion | VERIFIED | `FavoriteTracks` and `RecentTracks` own membership and library projections; platform deletion is separated from cross-feature reference cleanup. `SongRepository` retains the serialized mutation boundary and delegates statistics and rankings to `ListeningHistoryQueries`. |
| A11 Playlist and backup boundaries | VERIFIED | `PlaylistQueries` and `PlaylistSnapshotStore` separate side-effect-free reads from recovery snapshots; the rule card owns rule editing UI. The backup builder is separate from restore orchestration, with the existing v3 codec and durable rollback transaction. |
| A12 Lyrics boundary and rendering | VERIFIED | Lyrics owns parser, resolver, and online service. `SyncedLyricsPanel` owns active-line rendering, seeking and scroll lifecycle; the main view coordinates resolution and lyric actions. |
| A13 Settings and configuration ownership | VERIFIED | `SettingsGroups` owns setting definitions, `SettingsContent` owns search/rendering, and the page coordinates asynchronous actions. Scan filter and excluded-folder sections are separated from scan state and actions. |
| A14 Search and remaining large files | VERIFIED | Search uses `LibraryFilterPolicy` and has separate history and result renderers. Reviewed the remaining large coordinators and recorded their current responsibilities below. |
| A15 Tests and boundaries | VERIFIED | Feature and app tests follow their owners; shared integration/regression tests cover multiple modules. Queue serialization has a failure-then-success regression test; existing architecture, playback, parser, backup, storage, and UI tests pass. |
| A16 Documentation and governance | VERIFIED | Updated source ownership, playback and backup boundaries, native paths, and ledger. Relative Markdown links in README, AGENTS, architecture, and agent documentation were checked. |
| A17 Final verification | PARTIAL | Formatting, analyzer, Flutter coverage (264 tests), native JVM tests and debug APK build passed. API 37 emulator replacement install, library scan, checkpoint restore, playback notification controls, and portrait/landscape player passed. Embedded tag edit did not succeed on the disposable MP3 fixtures; their files remained byte-identical. Older-version and physical-device upgrade were not verified. |
| A18 Closeout | CODE VERIFIED; A17 FOLLOW-UP OPEN | Remaining code slices are covered by automated verification. The tag-write failure and older-version/physical-device upgrade remain open; see device evidence below. |

## Large-file disposition (current checkout)

Counts are current source line counts, excluding generated localization
dictionaries. These are review signals, not hard limits.

| Current path | Lines | Disposition |
|---|---:|---|
| `features/home/presentation/views/home_tab_view.dart` | 231 | Dashboard state/loading and section widgets extracted; page composes the header, library state, and ordered sections. |
| `features/playback/engine/just_audio_player.dart` | 1,031 | Authoritative engine façade; queue commits, stream publication and command sequencing stay together. |
| `features/playback/presentation/player_page.dart` | 335 | Player sheet gestures, theme and ambient artwork coordination; delegates responsive control layout. |
| `features/metadata/data/audio_metadata_reader.dart` | 321 | Read budget, dispatch, and seek-based ID3/FLAC traversal; delegates frame/comment and MP4 parsing. |
| `features/lyrics/presentation/player_lyrics_view.dart` | 512 | Coordinates lyric resolution, source selection, and editing; delegates synced rendering and controls. |
| `features/listening_history/presentation/listening_insights_page.dart` | 453 | Coordinates loading, selection, and clearing; data aggregation, chart, ranking, and metric cards are separate. |
| `features/search/presentation/search_page.dart` | 201 | Coordinates query, history and filter state; history and result slivers are separate. |
| `features/library/presentation/songs/songs_view.dart` | 501 | Coordinates lazy rows, scrolling, and selection; header and bulk actions are separate. |
| `features/settings/presentation/settings_page.dart` | 257 | Coordinates asynchronous actions; group definitions and filtered content are separate. |
| `features/library/presentation/scan/scan_page.dart` | 319 | Coordinates scan state and persistence; filter and exclusion sections are separate. |
| `features/backup/data/backup_service.dart` | 509 | Coordinates restore and recovery; export construction, codec, and rollback journal are separate. |
| `features/playlists/data/storage/playlist_db.dart` | 445 | Coordinates mutations; queries and raw recovery snapshots are separate. |
| `features/listening_history/data/listening_history_queries.dart` | 142 | Read/query responsibilities extracted from the library SongRepository; writes remain transactionally coordinated in the repository. |

## Device and data-upgrade verification

Legacy Hive compatibility is covered by `test/fixtures/hive_v2_2_3/` and
`test/src/core/storage/hive_ce_legacy_fixture_test.dart`.

The Android API 37 emulator accepted `adb install -r` over the existing
`2.4.2+13` debug install. The app retained its Hive data, discovered the
disposable MediaStore fixtures, and restored the paused queue at 00:28 of
00:46 on relaunch. Android published the Meloplay transport notification;
its play control resumed playback. Portrait and landscape player layouts
were reviewed on the emulator. This was a same-version replacement install,
so upgrading from an older app release and physical-device checks remain open.

The tag editor did not write the title to either disposable MP3 (including
the fixture with an ID3v2.3 title). Both files remained byte-identical; the
successful authorized-write path remains unverified on this emulator.

The owner clarified that the deleted Equalizer files were empty; the recovered
feature-owned copies therefore do not omit user content.
