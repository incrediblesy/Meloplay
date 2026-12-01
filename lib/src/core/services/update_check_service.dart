import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:package_info_plus/package_info_plus.dart';

/// Metadata describing an available app update from GitHub Releases.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.currentVersion,
    required this.releaseUrl,
    this.releaseNotes = '',
    this.downloadUrl,
  });

  final String latestVersion;
  final String currentVersion;
  final String releaseUrl;
  final String releaseNotes;
  final String? downloadUrl;
}

/// Checks GitHub Releases for newer SemVer versions using `dart:io` [HttpClient]
/// with zero extra dependencies.
class UpdateCheckService {
  UpdateCheckService({
    Uri? releaseUri,
    HttpClient Function()? httpClientFactory,
    Future<String> Function()? currentVersionProvider,
    Duration timeout = const Duration(seconds: 8),
  }) : _releaseUri =
           releaseUri ??
           Uri.parse(
             'https://api.github.com/repos/incrediblesy/Meloplay/releases/latest',
           ),
       _httpClientFactory = httpClientFactory ?? HttpClient.new,
       _currentVersionProvider =
           currentVersionProvider ?? _defaultCurrentVersion,
       _timeout = timeout;

  final Uri _releaseUri;
  final HttpClient Function() _httpClientFactory;
  final Future<String> Function() _currentVersionProvider;
  final Duration _timeout;

  static const String _userAgent =
      'Meloplay-UpdateCheck (https://github.com/incrediblesy/Meloplay)';

  static Future<String> _defaultCurrentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  /// Parses `v2.1.0+4` or `2.1.0` into `[major, minor, patch]`.
  static List<int> parseSemVer(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first.split('-').first;
    final parts = cleaned.split('.');
    return List<int>.generate(3, (i) {
      if (i >= parts.length) return 0;
      return int.tryParse(parts[i]) ?? 0;
    });
  }

  /// Returns `true` when [latest] is strictly newer than [current] by SemVer.
  static bool isNewerVersion(String latest, String current) {
    final l = parseSemVer(latest);
    final c = parseSemVer(current);
    for (var i = 0; i < 3; i++) {
      if (l[i] != c[i]) return l[i] > c[i];
    }
    return false;
  }

  /// Returns [AppUpdateInfo] if a newer GitHub release is available, or `null`
  /// if already up to date (or if the check fails silently when [throwOnError]
  /// is false).
  Future<AppUpdateInfo?> checkForUpdate({bool throwOnError = false}) async {
    final client = _httpClientFactory();
    client.connectionTimeout = _timeout;
    try {
      final currentVersion = await _currentVersionProvider();
      final request = await client.getUrl(_releaseUri).timeout(_timeout);
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');

      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        if (throwOnError) {
          throw HttpException('HTTP ${response.statusCode}', uri: _releaseUri);
        }
        return null;
      }

      final body = await response
          .transform(utf8.decoder)
          .join()
          .timeout(_timeout);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;

      final tagName = (decoded['tag_name'] as String?)?.trim() ?? '';
      final htmlUrl = (decoded['html_url'] as String?)?.trim() ?? '';
      if (tagName.isEmpty || htmlUrl.isEmpty) return null;

      if (!isNewerVersion(tagName, currentVersion)) return null;

      String? apkUrl;
      final assets = decoded['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map<String, dynamic>) {
            final name = (asset['name'] as String?)?.toLowerCase() ?? '';
            final url = asset['browser_download_url'] as String?;
            if (name.endsWith('.apk') && url != null && url.isNotEmpty) {
              apkUrl = url;
              break;
            }
          }
        }
      }

      return AppUpdateInfo(
        latestVersion: tagName.replaceFirst(RegExp(r'^[vV]'), ''),
        currentVersion: currentVersion,
        releaseUrl: htmlUrl,
        releaseNotes: (decoded['body'] as String?)?.trim() ?? '',
        downloadUrl: apkUrl,
      );
    } catch (_) {
      if (throwOnError) rethrow;
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
