import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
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
    Future<List<String>> Function()? supportedAbisProvider,
    Duration timeout = const Duration(seconds: 8),
  }) : _releaseUri =
           releaseUri ??
           Uri.parse(
             'https://api.github.com/repos/incrediblesy/Meloplay/releases/latest',
           ),
       _httpClientFactory = httpClientFactory ?? HttpClient.new,
       _currentVersionProvider =
           currentVersionProvider ?? _defaultCurrentVersion,
       _supportedAbisProvider = supportedAbisProvider ?? _defaultSupportedAbis,
       _timeout = timeout;

  final Uri _releaseUri;
  final HttpClient Function() _httpClientFactory;
  final Future<String> Function() _currentVersionProvider;
  final Future<List<String>> Function() _supportedAbisProvider;
  final Duration _timeout;

  static const String _userAgent =
      'Meloplay-UpdateCheck (https://github.com/incrediblesy/Meloplay)';

  /// Ordered longest-first so shorter ABI tokens (e.g. `x86`, `armeabi`)
  /// never match longer tokens (`x86_64`, `armeabi-v7a`).
  static const List<String> _canonicalAbis = [
    'armeabi-v7a',
    'arm64-v8a',
    'x86_64',
    'mips64',
    'riscv64',
    'armeabi',
    'x86',
    'mips',
  ];

  static final RegExp _legacyUniversalVersionApk = RegExp(
    r'^meloplay-v\d+\.\d+\.\d+\.apk$',
    caseSensitive: false,
  );

  static Future<String> _defaultCurrentVersion() async {
    final info = await PackageInfo.fromPlatform();
    return info.version;
  }

  static Future<List<String>> _defaultSupportedAbis() async {
    if (!Platform.isAndroid) return const [];
    try {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      return androidInfo.supportedAbis;
    } catch (_) {
      return const [];
    }
  }

  static const int _maxResponseBytes = 512 * 1024;
  static const String _officialRepoPrefix = '/incrediblesy/meloplay/releases/';
  static final RegExp _semVerTagPattern = RegExp(
    r'^[vV]?\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?$',
  );
  static final RegExp _safeApkNamePattern = RegExp(
    r'^[a-z0-9._-]+\.apk$',
    caseSensitive: false,
  );

  /// Verifies that [url] is an HTTPS URL without credentials pointing strictly
  /// to the official Meloplay GitHub repository releases path.
  static bool isTrustedOfficialUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return false;
    if (uri.userInfo.isNotEmpty) return false;
    if (uri.hasPort && uri.port != 443) return false;
    final normalized = uri.normalizePath();
    if (uri.pathSegments.any((segment) => segment == '.' || segment == '..')) {
      return false;
    }
    if (normalized.pathSegments.any(
      (segment) => segment == '.' || segment == '..',
    )) {
      return false;
    }
    if (uri.host.toLowerCase() != 'github.com') return false;
    final path = normalized.path.toLowerCase();
    if (!path.startsWith(_officialRepoPrefix)) return false;
    return path.length > _officialRepoPrefix.length;
  }

  /// Returns `true` when [raw] is a valid SemVer release tag (e.g. `v2.3.1`).
  static bool isValidSemVerTag(String raw, {bool allowPrerelease = false}) {
    final trimmed = raw.trim();
    if (!_semVerTagPattern.hasMatch(trimmed)) return false;
    if (!allowPrerelease && trimmed.split('+').first.contains('-')) {
      return false;
    }
    return true;
  }

  /// Extracts a canonical Android ABI from an APK filename anchored to the
  /// `.apk` suffix, or `null` if the filename does not specify a recognized ABI.
  static String? extractApkAbi(String filename) {
    final lower = filename.trim().toLowerCase();
    if (!_safeApkNamePattern.hasMatch(lower)) return null;
    final stem = lower.substring(0, lower.length - 4);
    for (final abi in _canonicalAbis) {
      if (stem == abi || stem.endsWith('-$abi') || stem.endsWith('_$abi')) {
        return abi;
      }
    }
    if (stem == 'arm64' || stem.endsWith('-arm64') || stem.endsWith('_arm64')) {
      return 'arm64-v8a';
    }
    return null;
  }

  /// Returns `true` only for explicitly labeled universal APKs or documented
  /// legacy universal release filenames.
  static bool isExplicitUniversalApk(String filename) {
    final lower = filename.trim().toLowerCase();
    if (!_safeApkNamePattern.hasMatch(lower)) return false;
    final stem = lower.substring(0, lower.length - 4);
    if (stem == 'universal' ||
        stem.endsWith('-universal') ||
        stem.endsWith('_universal')) {
      return true;
    }
    if (lower == 'app-release.apk' || lower == 'meloplay-release.apk') {
      return true;
    }
    return _legacyUniversalVersionApk.hasMatch(lower);
  }

  /// Selects the best matching APK download URL from GitHub Release [assets]
  /// for the device's [supportedAbis] priority list.
  static String? selectBestApkUrl(
    List<dynamic> assets,
    List<String> supportedAbis, {
    bool requireOfficialHost = false,
  }) {
    final apks = <(String name, String url, String? abi)>[];
    for (final asset in assets) {
      if (asset is Map<String, dynamic>) {
        final name = (asset['name'] as String?)?.trim().toLowerCase() ?? '';
        final url = (asset['browser_download_url'] as String?)?.trim();
        if (_safeApkNamePattern.hasMatch(name) &&
            url != null &&
            url.isNotEmpty) {
          if (requireOfficialHost && !isTrustedOfficialUrl(url)) continue;
          apks.add((name, url, extractApkAbi(name)));
        }
      }
    }
    if (apks.isEmpty) return null;

    for (final rawAbi in supportedAbis) {
      final abi = rawAbi.trim().toLowerCase();
      if (abi.isEmpty) continue;
      for (final apk in apks) {
        if (apk.$3 == abi) {
          return apk.$2;
        }
      }
    }

    for (final apk in apks) {
      if (apk.$3 == null && isExplicitUniversalApk(apk.$1)) {
        return apk.$2;
      }
    }

    // No compatible ABI or universal APK found — return null so the UI opens
    // the GitHub Releases page instead of recommending an incompatible APK.
    return null;
  }

  /// Parses `v2.1.0+4` or `2.1.0` into `[major, minor, patch]`.
  static List<int> parseSemVer(String raw) {
    final cleaned = raw
        .trim()
        .replaceFirst(RegExp(r'^[vV]'), '')
        .split('+')
        .first
        .split('-')
        .first;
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
  Future<AppUpdateInfo?> checkForUpdate({
    bool throwOnError = false,
    bool allowPrerelease = false,
  }) async {
    final client = _httpClientFactory();
    client.connectionTimeout = _timeout;
    final deadline = Stopwatch()..start();
    Duration remaining() {
      final left = _timeout - deadline.elapsed;
      if (left <= Duration.zero) {
        throw TimeoutException('Update check exceeded deadline', _timeout);
      }
      return left;
    }

    try {
      final currentVersion = await _currentVersionProvider().timeout(
        remaining(),
      );
      final request = await client.getUrl(_releaseUri).timeout(remaining());
      request.followRedirects = false;
      request.headers.set(HttpHeaders.userAgentHeader, _userAgent);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );

      final response = await request.close().timeout(remaining());
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>().timeout(remaining());
        if (throwOnError) {
          throw HttpException('HTTP ${response.statusCode}', uri: _releaseUri);
        }
        return null;
      }

      final chunks = <int>[];
      await for (final chunk in response.timeout(remaining())) {
        if (deadline.elapsed > _timeout) {
          throw TimeoutException('Update check exceeded deadline', _timeout);
        }
        if (chunks.length + chunk.length > _maxResponseBytes) {
          if (throwOnError) {
            throw const FormatException('Update response exceeds size limit');
          }
          return null;
        }
        chunks.addAll(chunk);
      }
      final body = utf8.decode(chunks);
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;

      final tagName = (decoded['tag_name'] as String?)?.trim() ?? '';
      final htmlUrl = (decoded['html_url'] as String?)?.trim() ?? '';
      if (!allowPrerelease && decoded['prerelease'] == true) {
        return null;
      }
      if (tagName.isEmpty ||
          htmlUrl.isEmpty ||
          !isValidSemVerTag(tagName, allowPrerelease: allowPrerelease)) {
        return null;
      }

      final enforceOfficial =
          _releaseUri.host.toLowerCase() == 'api.github.com';
      if (enforceOfficial && !isTrustedOfficialUrl(htmlUrl)) return null;

      if (!isNewerVersion(tagName, currentVersion)) return null;

      String? apkUrl;
      final assets = decoded['assets'];
      if (assets is List) {
        final abis = await _supportedAbisProvider().timeout(remaining());
        apkUrl = selectBestApkUrl(
          assets,
          abis,
          requireOfficialHost: enforceOfficial,
        );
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
