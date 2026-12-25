import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Privacy policy governing when Meloplay may contact LRCLIB.
enum OnlineLyricsPolicy {
  /// Never perform network requests (even manual lookup is disabled).
  off,

  /// Only perform online lookup when explicitly triggered by the user.
  manual,

  /// Automatically fetch online lyrics when offline/cached sources are absent.
  automatic,
}

OnlineLyricsPolicy parseOnlineLyricsPolicy(String? raw) {
  return switch (raw) {
    'off' => OnlineLyricsPolicy.off,
    'automatic' => OnlineLyricsPolicy.automatic,
    _ => OnlineLyricsPolicy.manual,
  };
}

/// Result returned by [OnlineLyricsService] from LRCLIB.
class OnlineLyricsResult {
  const OnlineLyricsResult({
    this.syncedLyrics,
    this.plainLyrics,
    this.instrumental = false,
    this.trackName,
    this.artistName,
    this.albumName,
    this.durationSeconds,
  });

  final String? syncedLyrics;
  final String? plainLyrics;
  final bool instrumental;
  final String? trackName;
  final String? artistName;
  final String? albumName;
  final int? durationSeconds;

  bool get hasSynced => syncedLyrics != null && syncedLyrics!.trim().isNotEmpty;
  bool get hasPlain => plainLyrics != null && plainLyrics!.trim().isNotEmpty;
  bool get isEmpty => !hasSynced && !hasPlain && !instrumental;
}

/// Candidate returned by [OnlineLyricsService.searchCandidates] for manual
/// disambiguation when multiple plausible matches exist.
class OnlineLyricsCandidate {
  const OnlineLyricsCandidate({
    required this.result,
    required this.confidenceScore,
  });

  final OnlineLyricsResult result;
  final int confidenceScore;
}

/// Thrown when an online lyrics request fails due to network/server error.
class OnlineLyricsException implements Exception {
  const OnlineLyricsException(this.message);
  final String message;

  @override
  String toString() => 'OnlineLyricsException: $message';
}

/// Fetches synced/plain lyrics from LRCLIB (`https://lrclib.net/api`) using
/// `dart:io` [HttpClient] with strict identity confidence filtering, response
/// bounds, and deadline enforcement.
class OnlineLyricsService {
  OnlineLyricsService({
    Uri? baseUri,
    HttpClient Function()? httpClientFactory,
    Duration timeout = const Duration(seconds: 8),
  }) : _baseUri = baseUri ?? Uri.parse('https://lrclib.net'),
       _httpClientFactory = httpClientFactory ?? HttpClient.new,
       _timeout = timeout;

  final Uri _baseUri;
  final HttpClient Function() _httpClientFactory;
  final Duration _timeout;

  static const String _userAgent =
      'Meloplay/2.4.7 (https://github.com/incrediblesy/Meloplay)';

  static const int minIdentityConfidenceWithArtist = 60;
  static const int minIdentityConfidenceWithoutArtist = 65;

  static final RegExp _noiseBrackets = RegExp(
    r'[\(\[\{][^)\]\}]*(official|video|audio|lyric|lyrics|visualizer|hd|hq|4k|remaster|kbps|flac|mp3|explicit|clean|version)[^)\]\}]*[\)\]\}]',
    caseSensitive: false,
  );
  static final RegExp _featBrackets = RegExp(
    r'[\(\[\{][^)\]\}]*(feat\.?|ft\.?|featuring)[^)\]\}]*[\)\]\}]',
    caseSensitive: false,
  );
  static final RegExp _fileExt = RegExp(
    r'\.(mp3|flac|wav|m4a|ogg|opus|aac|wma)$',
    caseSensitive: false,
  );
  static final RegExp _multiSpace = RegExp(r'\s+');
  static final RegExp _punctStrip = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);

  static const List<String> _versionMarkers = [
    'live',
    'remix',
    'acoustic',
    'cover',
    'instrumental',
    'karaoke',
    'sped up',
    'slowed',
  ];

  /// Strips noisy filename/tag suffixes like `(Official Video)` or `.mp3`
  /// while preserving meaningful version markers such as `(Live)` or `(Remix)`.
  static String cleanTag(String raw) {
    var cleaned = raw.replaceAll(_fileExt, '');
    cleaned = cleaned.replaceAll(_noiseBrackets, ' ');
    cleaned = cleaned.replaceAll(_multiSpace, ' ').trim();
    return cleaned.isEmpty ? raw.trim() : cleaned;
  }

  static String _normalizeForMatch(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(_punctStrip, ' ')
        .replaceAll(_multiSpace, ' ')
        .trim();
  }

  static String _stripFeatures(String raw) {
    return raw
        .replaceAll(_featBrackets, ' ')
        .replaceAll(_multiSpace, ' ')
        .trim();
  }

  static bool _isUnknown(String? value) {
    if (value == null) return true;
    final lower = value.trim().toLowerCase();
    return lower.isEmpty ||
        lower == '<unknown>' ||
        lower == 'unknown' ||
        lower == 'unknown artist' ||
        lower == 'unknown album';
  }

  static Set<String> _extractVersionMarkers(String normalized) {
    final found = <String>{};
    for (final marker in _versionMarkers) {
      if (RegExp('\\b${RegExp.escape(marker)}\\b').hasMatch(normalized)) {
        found.add(marker);
      }
    }
    return found;
  }

  /// Scores identity confidence `[0..130]` before lyric-type ranking, returning
  /// `null` if the candidate is incompatible (e.g. wrong artist, mismatched
  /// version marker, or excessive duration difference).
  static int? scoreCandidateIdentity(
    OnlineLyricsResult candidate, {
    required String queryTitle,
    String? queryArtist,
    String? queryAlbum,
    int? durationSec,
  }) {
    final normQueryTitle = _normalizeForMatch(cleanTag(queryTitle));
    final normQueryTitleNoFeat = _normalizeForMatch(
      _stripFeatures(cleanTag(queryTitle)),
    );
    final rawCandTitle = candidate.trackName;

    var score = 0;
    if (rawCandTitle != null && rawCandTitle.trim().isNotEmpty) {
      final normCandTitle = _normalizeForMatch(cleanTag(rawCandTitle));
      final normCandTitleNoFeat = _normalizeForMatch(
        _stripFeatures(cleanTag(rawCandTitle)),
      );

      if (normCandTitle == normQueryTitle) {
        score += 50;
      } else if (normCandTitleNoFeat == normQueryTitleNoFeat &&
          normQueryTitleNoFeat.isNotEmpty) {
        score += 40;
      } else if (normCandTitle.contains(normQueryTitleNoFeat) ||
          normQueryTitleNoFeat.contains(normCandTitle)) {
        score += 20;
      } else {
        return null;
      }

      // Check version marker compatibility (e.g. Live vs Studio, Remix vs Original).
      final qMarkers = _extractVersionMarkers(normQueryTitle);
      final cMarkers = _extractVersionMarkers(normCandTitle);
      if (qMarkers.length != cMarkers.length ||
          !qMarkers.containsAll(cMarkers)) {
        return null;
      }
    } else {
      // Exact /api/get responses in tests/mocks may omit metadata fields;
      // treat missing metadata as neutral only when artist wasn't contradicted.
      score += 45;
    }

    final normQueryArtist = queryArtist != null
        ? _normalizeForMatch(queryArtist)
        : null;
    final rawCandArtist = candidate.artistName;

    if (normQueryArtist != null && normQueryArtist.isNotEmpty) {
      if (rawCandArtist != null && rawCandArtist.trim().isNotEmpty) {
        final normCandArtist = _normalizeForMatch(rawCandArtist);
        if (normCandArtist == normQueryArtist) {
          score += 45;
        } else if (normCandArtist.contains(normQueryArtist) ||
            normQueryArtist.contains(normCandArtist)) {
          score += 25;
        } else {
          // Incompatible artist: reject regardless of synced lyrics.
          return null;
        }
      } else {
        score += 20;
      }
    }

    if (durationSec != null && candidate.durationSeconds != null) {
      final diff = (durationSec - candidate.durationSeconds!).abs();
      if (diff <= 3) {
        score += 25;
      } else if (diff <= 10) {
        score += 15;
      } else if (diff <= 25) {
        score += 5;
      } else {
        return null;
      }
    } else if (normQueryArtist == null) {
      // Without artist, require duration corroboration if available or higher
      // title confidence.
      if (durationSec != null && candidate.durationSeconds == null) {
        score -= 5;
      }
    }

    if (queryAlbum != null && candidate.albumName != null) {
      if (_normalizeForMatch(queryAlbum) ==
          _normalizeForMatch(candidate.albumName!)) {
        score += 10;
      }
    }

    final threshold = normQueryArtist != null
        ? minIdentityConfidenceWithArtist
        : minIdentityConfidenceWithoutArtist;
    return score >= threshold ? score : null;
  }

  /// Fetches lyrics for a track: tries exact `/api/get` first, then falls back
  /// to `/api/search` picking the highest-confidence candidate that meets
  /// identity thresholds before ranking lyric quality.
  Future<OnlineLyricsResult?> fetchLyrics({
    required String title,
    String? artist,
    String? album,
    int? durationMs,
  }) async {
    final cleanTitle = cleanTag(title);
    if (cleanTitle.isEmpty) return null;

    final cleanArtist = _isUnknown(artist) ? null : cleanTag(artist!);
    final cleanAlbum = _isUnknown(album) ? null : cleanTag(album!);
    final durationSec = durationMs != null && durationMs > 0
        ? (durationMs / 1000).round()
        : null;

    // 1. Exact lookup when both title & artist are known.
    if (cleanArtist != null) {
      final exactParams = <String, String>{
        'track_name': cleanTitle,
        'artist_name': cleanArtist,
        'album_name': ?cleanAlbum,
        if (durationSec != null) 'duration': '$durationSec',
      };
      final exact = await _getJson('/api/get', exactParams);
      if (exact is Map<String, dynamic>) {
        final parsed = _fromJson(exact);
        if (!parsed.isEmpty) {
          final confidence = scoreCandidateIdentity(
            parsed,
            queryTitle: cleanTitle,
            queryArtist: cleanArtist,
            queryAlbum: cleanAlbum,
            durationSec: durationSec,
          );
          if (confidence != null) return parsed;
        }
      }
    }

    // 2. Fallback search with identity-first filtering.
    final candidates = await searchCandidates(
      title: cleanTitle,
      artist: cleanArtist,
      album: cleanAlbum,
      durationMs: durationMs,
    );
    if (candidates.isNotEmpty) {
      return candidates.first.result;
    }

    return null;
  }

  /// Searches `/api/search` and returns plausible candidates sorted by
  /// identity confidence and lyric quality (synced > plain > instrumental).
  Future<List<OnlineLyricsCandidate>> searchCandidates({
    required String title,
    String? artist,
    String? album,
    int? durationMs,
  }) async {
    final cleanTitle = cleanTag(title);
    if (cleanTitle.isEmpty) return const [];

    final cleanArtist = _isUnknown(artist) ? null : cleanTag(artist!);
    final cleanAlbum = _isUnknown(album) ? null : cleanTag(album!);
    final durationSec = durationMs != null && durationMs > 0
        ? (durationMs / 1000).round()
        : null;

    final searchParams = cleanArtist != null
        ? <String, String>{'track_name': cleanTitle, 'artist_name': cleanArtist}
        : <String, String>{'q': cleanTitle};

    final search = await _getJson('/api/search', searchParams);
    if (search is! List || search.isEmpty) return const [];

    final plausible = <OnlineLyricsCandidate>[];
    for (final item in search) {
      if (item is! Map<String, dynamic>) continue;
      final result = _fromJson(item);
      if (result.isEmpty) continue;

      final identityScore = scoreCandidateIdentity(
        result,
        queryTitle: cleanTitle,
        queryArtist: cleanArtist,
        queryAlbum: cleanAlbum,
        durationSec: durationSec,
      );
      if (identityScore == null) continue;

      plausible.add(
        OnlineLyricsCandidate(result: result, confidenceScore: identityScore),
      );
    }

    plausible.sort((a, b) {
      final typeDiff = _lyricTypeWeight(b.result) - _lyricTypeWeight(a.result);
      final scoreDiff = b.confidenceScore - a.confidenceScore;
      // Identity confidence dominates when gap >= 15; otherwise prefer synced.
      if (scoreDiff.abs() >= 15) return scoreDiff;
      if (typeDiff != 0) return typeDiff;
      return scoreDiff;
    });

    return plausible;
  }

  static int _lyricTypeWeight(OnlineLyricsResult r) {
    if (r.hasSynced) return 3;
    if (r.hasPlain) return 2;
    if (r.instrumental) return 1;
    return 0;
  }

  OnlineLyricsResult _fromJson(Map<String, dynamic> map) {
    String? optionalString(String key) {
      final value = map[key];
      if (value == null || value is String) return value as String?;
      throw const OnlineLyricsException('Malformed lyrics response');
    }

    final rawDuration = map['duration'];
    final durationSeconds = switch (rawDuration) {
      null => null,
      final num value when value.isFinite => value.round(),
      _ => throw const OnlineLyricsException('Malformed lyrics response'),
    };
    final instrumental = map['instrumental'];
    if (instrumental != null && instrumental is! bool) {
      throw const OnlineLyricsException('Malformed lyrics response');
    }
    return OnlineLyricsResult(
      syncedLyrics: optionalString('syncedLyrics'),
      plainLyrics: optionalString('plainLyrics'),
      instrumental: instrumental == true,
      trackName: optionalString('trackName') ?? optionalString('name'),
      artistName: optionalString('artistName'),
      albumName: optionalString('albumName'),
      durationSeconds: durationSeconds,
    );
  }

  static const int _maxResponseBytes = 512 * 1024;

  Future<dynamic> _getJson(String path, Map<String, String> queryParams) async {
    final uri = _baseUri.replace(path: path, queryParameters: queryParams);
    final client = _httpClientFactory();
    client.connectionTimeout = _timeout;
    final deadline = Stopwatch()..start();
    Duration remaining() {
      final left = _timeout - deadline.elapsed;
      if (left <= Duration.zero) {
        throw TimeoutException('Lyrics request exceeded deadline', _timeout);
      }
      return left;
    }

    try {
      final request = await client.getUrl(uri).timeout(remaining());
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(remaining());
      if (response.statusCode == HttpStatus.notFound) {
        await response.drain<void>().timeout(remaining());
        return null;
      }
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>().timeout(remaining());
        throw OnlineLyricsException('HTTP ${response.statusCode}');
      }
      final chunks = <int>[];
      await for (final chunk in response.timeout(remaining())) {
        if (deadline.elapsed > _timeout) {
          throw TimeoutException('Lyrics request exceeded deadline', _timeout);
        }
        if (chunks.length + chunk.length > _maxResponseBytes) {
          throw const OnlineLyricsException('Lyrics response exceeds limit');
        }
        chunks.addAll(chunk);
      }
      final body = utf8.decode(chunks);
      return jsonDecode(body);
    } on TimeoutException {
      throw const OnlineLyricsException('Request timed out');
    } on SocketException {
      throw const OnlineLyricsException('No internet connection');
    } on FormatException {
      throw const OnlineLyricsException('Malformed lyrics response');
    } on OnlineLyricsException {
      rethrow;
    } catch (e) {
      throw OnlineLyricsException(e.toString());
    } finally {
      client.close(force: true);
    }
  }
}
