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
| A05 Media gateway and shared presentation | IN PROGRESS | Neutral media models are split from `MediaLibrary`; canonical index/grouping and artwork/shared collection/song UI moved to `shared/media/`. Remaining cross-feature presentation code is consolidated under `shared/presentation/`; the duplicate `core/shared/` tree is removed. Albums/Artists use adaptive square-art grids; Genres use compact horizontal category tiles. Albums/Artists now share `CollectionBrowseLayout` for grid/list sliver composition; collection-specific row/tile decomposition remains. |
| A06 Audio façade and queue decomposition | IN PROGRESS | Pure `AudioSourceMapper`, bounded `ReplayGainMetadataCache`, and generation-guarded `ReplayGainCoordinator` extracted. `JustAudioPlayer` delegates source mapping and ReplayGain lookup/cache/scale coordination while retaining authoritative volume, playback-command, and queue ownership. Queue serialization, checkpoint and focus responsibilities remain in the façade. |
| A07 Playback BLoC and presentation | IN PROGRESS | Player BLoC, pages and widgets moved to `features/playback/`; reusable playback controls/sheets now live under `shared/presentation/`, and deeper page/queue/artwork decomposition remains. |
| A08 Metadata parser modules | VERIFIED | Bounded seekable byte sources/read budget and public lyrics/ReplayGain models have dedicated modules. ID3 frame parsing, FLAC/Vorbis/Opus comments, and bounded M4A/MP4 parsing/traversal are owned by `Id3MetadataParser`, `VorbisCommentParser`, and `Mp4MetadataParser`; the reader keeps format dispatch and bounded ID3/FLAC traversal. |
| A09 Native Kotlin organization | VERIFIED | Kotlin sources grouped into `media`, `metadata`, and `widget` packages; manifest, test package, `MainActivity`, and resource imports updated without changing application ID or channel names. `:app:testDebugUnitTest` and debug APK build pass. |
| A10 History, favorites and deletion | IN PROGRESS | Favorites moved to Library; recents/insights and stats moved to Listening History; SongRepository remains the mutation façade. Read-side listening-stat summaries, play-count queries and most-played ranking now delegate to `ListeningHistoryQueries` in Listening History. Deletion and favorites/recents mutations remain in the façade. Daily activity chart, ranked breakdown cards, and summary metric tiles are dedicated presentation widgets. |
| A11 Playlist and backup boundaries | IN PROGRESS | Playlist persistence/M3U and backup implementation moved to their feature data owners. Deep PlaylistDB/smart-builder/backup decomposition remains. Backup v3 and rollback tests pass. |
| A12 Lyrics boundary and rendering | IN PROGRESS | Parser/resolver/online service and player lyrics presentation moved under Lyrics. `PlayerLyricsActionBar` now owns lyric action controls and offset UI; renderer/loading/active-line responsibilities remain together. |
| A13 Settings and configuration ownership | IN PROGRESS | Appearance, equalizer, locale/settings, scan, backup restore and tag editor moved to owners. `SettingsContent` now owns searchable group filtering and list rendering, with settings actions remaining in the page. Other section/action decomposition remains. |
| A14 Search and remaining large files | IN PROGRESS | Search uses LibraryFilterPolicy; recent-search rendering and the state-driven result/sliver renderer are extracted to feature widgets. `search_page.dart` is now a ~200-line query/history coordinator; remaining large-file review is still needed. |
| A15 Tests and boundaries | IN PROGRESS | Architecture guardrails extended; tests covering metadata, lyrics, playback, playlists, backup, appearance/settings, app routing, shared presentation, storage, updates, and library ownership moved under paths matching current owners. Listening Insights tests now live under Listening History. Added focused `ReplayGainCoordinator` stale-result/mode-reset tests plus the recent Settings, collection, Lyrics, Listening History, and Search presentation tests. Metadata reader tests cover extracted Vorbis and MP4 parsers through FLAC/OGG/M4A fixtures, malformed atoms, and bounded tail reads. Remaining legacy test locations and seam coverage still need review. |
| A16 Documentation and governance | IN PROGRESS | README architecture tree, architecture document, AGENTS, core rule and relevant skill paths updated. Further stale-path/link review should follow completion of remaining moves. |
| A17 Final verification | VERIFIED (device checks pending) | After extracting ID3, Vorbis, and MP4 metadata parsers, `flutter test --coverage` passed (263 tests), `flutter analyze --fatal-infos`, format check, and `git diff --check` passed. `:app:testDebugUnitTest` and a debug APK build passed after Kotlin reorganization. No physical device/emulator upgrade or visual verification was performed. |
| A18 Closeout | IN PROGRESS | This ledger records known incomplete tasks and current large-file disposition. Refactor is not complete. Architecture slices have been committed locally; no release, version bump or push was made. |

## Large-file disposition (current checkout)

Counts are current source line counts, excluding generated localization
dictionaries. These are review signals, not hard limits.

| Current path | Lines | Disposition |
|---|---:|---|
| `features/home/presentation/views/home_tab_view.dart` | 231 | Dashboard state/loading and section widgets extracted; page composes the header, library state, and ordered sections. |
| `features/playback/engine/just_audio_player.dart` | 1,116 | Remains the sole authoritative orchestration façade; source mapping and ReplayGain lookup/cache/scale coordination are extracted. Queue serialization, checkpoint and focus responsibilities remain. |
| `features/metadata/data/audio_metadata_reader.dart` | 518 | Bounded format dispatch, seek-based ID3/FLAC traversal, and ID3 parsing remain; Vorbis/Opus and M4A/MP4 parsers are separate collaborators. |
| `features/lyrics/presentation/player_lyrics_view.dart` | 891 | Ownership moved; action controls extracted to `widgets/player_lyrics_action_bar.dart`; renderer/loading/active-line responsibilities remain together. |
| `features/listening_history/presentation/listening_insights_page.dart` | 453 | Daily chart, ranked breakdowns, and summary metric tiles extracted; page orchestration remains. |
| `features/search/presentation/search_page.dart` | 201 | Recent history and result/sliver rendering extracted; query/history/filter state coordination remains. |
| `features/library/presentation/songs/songs_view.dart` | 619 | Library ownership and independent bulk-action coordinator are in place; page decomposition remains. |
| `features/settings/presentation/settings_page.dart` | 652 | Settings ownership moved; section/action decomposition remains. |
| `features/library/presentation/scan/scan_page.dart` | 626 | Library ownership moved; filter/exclusion section decomposition remains. |
| `features/backup/data/backup_service.dart` | 606 | Existing codec/transaction split retained; no further extraction made. |
| `features/playlists/data/storage/playlist_db.dart` | 578 | Playlist ownership moved; record/snapshot/query responsibilities remain together. |
| `features/listening_history/data/listening_history_queries.dart` | 142 | Read/query responsibilities extracted from the library SongRepository; writes remain transactionally coordinated in the repository. |

## Device and data-upgrade verification

Legacy Hive compatibility is covered by `test/fixtures/hive_v2_2_3/` and
`test/src/core/services/hive_ce_legacy_fixture_test.dart`. This is not a
substitute for installing/upgrading an existing app on a physical test device.
No device/emulator visual, media-library upgrade, playback notification, or
safe tag-edit-copy verification was available in this run.

The owner clarified that the deleted Equalizer files were empty; the recovered
feature-owned copies therefore do not omit user content.
