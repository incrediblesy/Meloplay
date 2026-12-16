---
name: meloplay-performance
description: >-
  Guides performance optimization, bounded caches, large-library indexing,
  and profile-mode measurement for Meloplay. Use when modifying MediaLibraryIndex,
  ArtworkMemoryCache, SmartPlaylistEvaluator, list virtualization, or playback
  stream subscriptions.
---

# Meloplay Performance Invariants

## 1. Bounded Caches & Seek-Based I/O
- `ArtworkColorExtractor` decodes bounded thumbnails, selects colors with Material Color Utilities quantization/scoring, and keeps a bounded invalidatable cache; stale async extraction must not repopulate invalidated entries.
- **Artwork cache**: Keep `ArtworkMemoryCache` generation-guarded with its 24 MiB byte budget and 30s expiring negative cache. Pre-size `CachedArtwork` `decodeSize` to match display dimensions.
- **Metadata reads**: `AudioMetadataReader` must use seek-based `RandomAccessFile` traversal (`maxTotalBytesRead = 2 MiB`, `maxMetadataPayloadBytes = 512 KiB`) so large `mdat` or `APIC` payloads are skipped rather than loaded into RAM.
- **ReplayGain cache**: Keep `JustAudioPlayer`'s ReplayGain LRU cache bounded (`256` entries) and keyed by `path|size|modifiedMs` so tag edits invalidate stale entries.
- **Lyric imports**: Bound external `.lrc` imports and sidecar reads to `256 KiB` / `10,000` timestamp entries in `LrcParser`.

## 2. Large-Library Indexing & Rebuild Hygiene
- **Single snapshot**: Query MediaStore once via `MediaLibraryIndex.getSnapshot` and share in-memory filtering/sorting rather than triggering per-widget queries.
- **O(n) lookups**: Use `Map`/`Set` keyed by song/album ID rather than nested `O(n²)` scans.
- **Low rebuild frequency**: Use `CurrentSongScope` (`InheritedModel`) in song lists and `RepaintBoundary` around `SeekBar` and `PlayerBottomAppBar` so 200 ms position ticks never rebuild full pages or Home/Stats sections.
- **Reduced motion**: Honor `MediaQuery.disableAnimationsOf(context)` so decorative animations (Vinyl spin, EQ bars, transitions) stop when paused or reduced motion is enabled.

## 3. Measurement Recipe
- **Synthetic stress benchmarks**: Run `flutter test test/src/core/performance/performance_and_edge_cases_test.dart` (covers 10,000-song folder grouping, 2,000-line LRC parsing, 5,000-track M3U, 5,000-song Most Played sort, and 10,000-track `SmartPlaylistEvaluator`).
- **On-device profiling**: Measure frame times, startup, and memory in `--profile` or `--release` mode on a real Android device (`flutter run --profile -d <device-id>`), never debug mode alone.
- For player changes, record device, refresh rate, build mode, and actual UI/raster frame timings for opening and closing Now Playing, fast track changes, and play/pause. Animation duration and widget tests do not establish frame performance.
