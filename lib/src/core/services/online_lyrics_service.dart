import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Result returned by [OnlineLyricsService] from LRCLIB.
class OnlineLyricsResult {
  const OnlineLyricsResult({
    this.syncedLyrics,
    this.plainLyrics,
    this.instrumental = false,
  });

  final String? syncedLyrics;
  final String? plainLyrics;
  final bool instrumental;

  bool get hasSynced => syncedLyrics != null && syncedLyrics!.trim().isNotEmpty;
  bool get hasPlain => plainLyrics != null && plainLyrics!.trim().isNotEmpty;
  bool get isEmpty => !hasSynced && !hasPlain && !instrumental;
}

/// Thrown when an online lyrics request fails due to network/server error.
class OnlineLyricsException implements Exception {
  const OnlineLyricsException(this.message);
  final String message;

  @override
  String toString() => 'OnlineLyricsException: $message';
}

/// Fetches synced/plain lyrics from LRCLIB (`https://lrclib.net/api`) using
/// `dart:io` [HttpClient] with zero external package dependencies.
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
      'Meloplay/2.0.1 (https://github.com/incrediblesy/Meloplay)';

  static final RegExp _noiseBrackets = RegExp(
    r'[\(\[\{][^)\]\}]*(official|video|audio|lyric|lyrics|visualizer|hd|hq|4k|remaster|kbps|flac|mp3|explicit|clean|version)[^)\]\}]*[\)\]\}]',
    caseSensitive: false,
  );
  static final RegExp _fileExt = RegExp(
    r'\.(mp3|flac|wav|m4a|ogg|opus|aac|wma)$',
    caseSensitive: false,
  );
  static final RegExp _multiSpace = RegExp(r'\s+');

  /// Strips noisy filename/tag suffixes like `(Official Video)` or `.mp3`.
  static String cleanTag(String raw) {
    var cleaned = raw.replaceAll(_fileExt, '');
    cleaned = cleaned.replaceAll(_noiseBrackets, ' ');
    cleaned = cleaned.replaceAll(_multiSpace, ' ').trim();
    return cleaned.isEmpty ? raw.trim() : cleaned;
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

  /// Fetches lyrics for a track: tries exact `/api/get` first, then falls back
  /// to `/api/search` picking the best synced + duration-matched candidate.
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
        if (!parsed.isEmpty) return parsed;
      }
    }

    // 2. Fallback search.
    final searchParams = cleanArtist != null
        ? <String, String>{
            'track_name': cleanTitle,
            'artist_name': cleanArtist,
          }
        : <String, String>{'q': cleanTitle};

    final search = await _getJson('/api/search', searchParams);
    if (search is List && search.isNotEmpty) {
      final best = _pickBestCandidate(search, durationSec: durationSec);
      if (best != null && !best.isEmpty) return best;
    }

    return null;
  }

  OnlineLyricsResult? _pickBestCandidate(
    List<dynamic> candidates, {
    int? durationSec,
  }) {
    OnlineLyricsResult? best;
    var bestScore = -1;

    for (final item in candidates) {
      if (item is! Map<String, dynamic>) continue;
      final result = _fromJson(item);
      if (result.isEmpty) continue;

      var score = 0;
      if (result.hasSynced) {
        score += 100;
      } else if (result.hasPlain) {
        score += 50;
      } else if (result.instrumental) {
        score += 20;
      }

      final candidateDuration = (item['duration'] as num?)?.round();
      if (durationSec != null && candidateDuration != null) {
        final diff = (durationSec - candidateDuration).abs();
        if (diff <= 3) {
          score += 40;
        } else if (diff <= 10) {
          score += 20;
        } else if (diff <= 20) {
          score += 5;
        }
      }

      if (score > bestScore) {
        bestScore = score;
        best = result;
      }
    }
    return best;
  }

  OnlineLyricsResult _fromJson(Map<String, dynamic> map) {
    return OnlineLyricsResult(
      syncedLyrics: map['syncedLyrics'] as String?,
      plainLyrics: map['plainLyrics'] as String?,
      instrumental: map['instrumental'] == true,
    );
  }

  Future<dynamic> _getJson(String path, Map<String, String> queryParams) async {
    final uri = _baseUri.replace(path: path, queryParameters: queryParams);
    final client = _httpClientFactory();
    client.connectionTimeout = _timeout;
    try {
      final request = await client.getUrl(uri).timeout(_timeout);
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(_timeout);
      if (response.statusCode == HttpStatus.notFound) {
        await response.drain<void>();
        return null;
      }
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        throw OnlineLyricsException('HTTP ${response.statusCode}');
      }
      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_timeout);
      return jsonDecode(body);
    } on TimeoutException {
      throw const OnlineLyricsException('Request timed out');
    } on SocketException {
      throw const OnlineLyricsException('No internet connection');
    } on OnlineLyricsException {
      rethrow;
    } catch (e) {
      throw OnlineLyricsException(e.toString());
    } finally {
      client.close(force: true);
    }
  }
}
