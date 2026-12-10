import 'package:meloplay/src/features/metadata/data/audio_metadata_reader.dart';
import 'package:meloplay/src/features/lyrics/data/lrc_parser.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/features/lyrics/data/online_lyrics_service.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';

/// Typed origin of resolved lyrics for a track.
enum LyricsSourceType {
  userOverride,
  sidecar,
  embedded,
  cachedOnline,
  online,
  instrumental,
  none,
  error,
}

/// Resolved lyrics payload produced by [LyricsResolver].
class LyricsResolution {
  const LyricsResolution({
    required this.sourceType,
    this.lines = const [],
    this.plainText,
    this.errorMessage,
  });

  final LyricsSourceType sourceType;
  final List<LrcLine> lines;
  final String? plainText;
  final String? errorMessage;

  bool get isInstrumental => sourceType == LyricsSourceType.instrumental;
  bool get hasLyrics =>
      lines.isNotEmpty || (plainText != null && plainText!.trim().isNotEmpty);

  String? get sourceLocalizationKey => switch (sourceType) {
    LyricsSourceType.userOverride => 'lyricsSourceUserOverride',
    LyricsSourceType.sidecar => 'lyricsSourceSidecar',
    LyricsSourceType.embedded => 'lyricsSourceEmbedded',
    LyricsSourceType.cachedOnline => 'lyricsSourceCached',
    LyricsSourceType.online => 'lyricsSourceOnline',
    _ => null,
  };
}

/// Resolves lyrics in strict privacy-respecting, user-override-preserving order:
/// 1. Explicit user override (`user_lyrics_override_<songId>`)
/// 2. Sidecar `.lrc`
/// 3. Embedded audio metadata
/// 4. Cached online result (`custom_lyrics_<songId>`)
/// 5. Online LRCLIB lookup (only when [OnlineLyricsPolicy.automatic], or
///    `forceOnline: true` when policy != [OnlineLyricsPolicy.off])
class LyricsResolver {
  LyricsResolver({
    AppStorage? storage,
    OnlineLyricsService? onlineService,
    Future<List<LrcLine>> Function(String filePath)? loadSidecar,
    Future<EmbeddedLyrics?> Function(String filePath)? loadEmbedded,
  }) : _storage = storage,
       _onlineService = onlineService ?? OnlineLyricsService(),
       _loadSidecar = loadSidecar ?? LrcParser.loadSidecar,
       _loadEmbedded = loadEmbedded ?? AudioMetadataReader.readLyricsFromFile;

  static const String instrumentalMarker = '__INSTRUMENTAL__';

  final AppStorage? _storage;
  final OnlineLyricsService _onlineService;
  final Future<List<LrcLine>> Function(String filePath) _loadSidecar;
  final Future<EmbeddedLyrics?> Function(String filePath) _loadEmbedded;

  static String userOverrideKey(int songId) =>
      '${HiveBox.lyricsOverridePrefix}$songId';
  static String onlineCacheKey(int songId) => 'custom_lyrics_$songId';

  OnlineLyricsPolicy getPolicy() {
    final raw = _storage?.getNullable<String>(HiveBox.onlineLyricsPolicyKey);
    return parseOnlineLyricsPolicy(raw);
  }

  Future<void> setPolicy(OnlineLyricsPolicy policy) async {
    await _storage?.setValue(HiveBox.onlineLyricsPolicyKey, policy.name);
  }

  bool hasUserOverride(int songId) {
    final raw = _storage?.getNullable<String>(userOverrideKey(songId));
    return raw != null && raw.trim().isNotEmpty;
  }

  Future<void> saveUserOverride(int songId, String content) async {
    await _storage?.setValue(userOverrideKey(songId), content);
  }

  Future<void> clearUserOverride(int songId) async {
    await _storage?.deleteValue(userOverrideKey(songId));
  }

  Future<LyricsResolution> resolve(
    SongModel song, {
    bool forceOnline = false,
  }) async {
    final policy = getPolicy();

    if (!forceOnline) {
      // 1. Explicit user override takes highest priority until reset.
      final overrideRaw = _storage?.getNullable<String>(
        userOverrideKey(song.id),
      );
      if (overrideRaw != null && overrideRaw.trim().isNotEmpty) {
        final parsed = LrcParser.parse(overrideRaw);
        return LyricsResolution(
          sourceType: LyricsSourceType.userOverride,
          lines: parsed,
          plainText: parsed.isEmpty ? overrideRaw.trim() : null,
        );
      }

      // 2. Sidecar .lrc file.
      final sidecar = await _loadSidecar(song.data);
      if (sidecar.isNotEmpty) {
        return LyricsResolution(
          sourceType: LyricsSourceType.sidecar,
          lines: sidecar,
        );
      }

      // 3. Embedded lyrics.
      final embedded = await _loadEmbedded(song.data);
      if (embedded != null && !embedded.isEmpty) {
        return LyricsResolution(
          sourceType: LyricsSourceType.embedded,
          lines: embedded.syncedLines,
          plainText: embedded.hasSynced ? null : embedded.plainText?.trim(),
        );
      }

      // 4. Cached online lyrics.
      final cachedRaw = _storage?.getNullable<String>(onlineCacheKey(song.id));
      if (cachedRaw != null && cachedRaw.trim().isNotEmpty) {
        if (cachedRaw.trim() == instrumentalMarker) {
          return const LyricsResolution(
            sourceType: LyricsSourceType.instrumental,
          );
        }
        final parsed = LrcParser.parse(cachedRaw);
        return LyricsResolution(
          sourceType: LyricsSourceType.cachedOnline,
          lines: parsed,
          plainText: parsed.isEmpty ? cachedRaw.trim() : null,
        );
      }
    }

    // 5. Online lookup only when permitted by privacy policy.
    final canFetchOnline =
        policy == OnlineLyricsPolicy.automatic ||
        (forceOnline && policy != OnlineLyricsPolicy.off);
    if (!canFetchOnline) {
      return const LyricsResolution(sourceType: LyricsSourceType.none);
    }

    try {
      final result = await _onlineService.fetchLyrics(
        title: song.title,
        artist: song.artist,
        album: song.album,
        durationMs: song.duration,
      );
      if (result == null || result.isEmpty) {
        return const LyricsResolution(sourceType: LyricsSourceType.none);
      }
      return await _cacheAndBuildOnline(song.id, result);
    } on OnlineLyricsException catch (e) {
      return LyricsResolution(
        sourceType: LyricsSourceType.error,
        errorMessage: e.message,
      );
    }
  }

  Future<LyricsResolution> applySelectedCandidate(
    int songId,
    OnlineLyricsResult result,
  ) {
    return _cacheAndBuildOnline(songId, result);
  }

  Future<LyricsResolution> _cacheAndBuildOnline(
    int songId,
    OnlineLyricsResult result,
  ) async {
    if (result.hasSynced) {
      final parsed = LrcParser.parse(result.syncedLyrics!);
      if (parsed.isNotEmpty) {
        await _storage?.setValue(onlineCacheKey(songId), result.syncedLyrics!);
        return LyricsResolution(
          sourceType: LyricsSourceType.online,
          lines: parsed,
        );
      }
    }
    if (result.hasPlain) {
      final plain = result.plainLyrics!.trim();
      await _storage?.setValue(onlineCacheKey(songId), plain);
      return LyricsResolution(
        sourceType: LyricsSourceType.online,
        plainText: plain,
      );
    }
    if (result.instrumental) {
      await _storage?.setValue(onlineCacheKey(songId), instrumentalMarker);
      return const LyricsResolution(sourceType: LyricsSourceType.instrumental);
    }
    return const LyricsResolution(sourceType: LyricsSourceType.none);
  }
}
