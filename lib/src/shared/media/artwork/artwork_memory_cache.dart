import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Bounded, generation-guarded in-memory artwork cache (raw bytes + optional
/// provider objects). Kept UI-free so playback/data layers can use it without
/// depending on presentation widgets or app composition.
class ArtworkMemoryCache {
  ArtworkMemoryCache._();

  static const int _maxEntries = 300;
  static const int _maxTotalBytes = 24 * 1024 * 1024;
  static const Duration _negativeCacheTtl = Duration(seconds: 30);
  static const int _maxConcurrentLoads = 6;
  static int _activeLoads = 0;
  static int _generation = 0;
  static int _totalBytes = 0;
  static final Map<String, int> _baseGenerations = {};
  static final Queue<Completer<void>> _waitQueue = Queue<Completer<void>>();
  static final LinkedHashMap<String, Uint8List?> _byteCache =
      LinkedHashMap<String, Uint8List?>();
  static final LinkedHashMap<String, Object?> _providerCache =
      LinkedHashMap<String, Object?>();
  static final Map<String, DateTime> _negativeCachedAt = {};
  static final Map<String, Future<Uint8List?>> _inFlight = {};

  /// App composition installs this resolver so data/engine layers never import
  /// the service locator directly.
  static MediaLibrary? Function()? defaultMediaLibrary;

  static Future<void> _acquireSlot() {
    if (_activeLoads < _maxConcurrentLoads) {
      _activeLoads++;
      return Future.value();
    }
    final completer = Completer<void>();
    _waitQueue.add(completer);
    return completer.future;
  }

  static void _releaseSlot() {
    if (_waitQueue.isNotEmpty) {
      _waitQueue.removeFirst().complete();
    } else if (_activeLoads > 0) {
      _activeLoads--;
    }
  }

  static String keyFor(int id, ArtworkKind type, int size) =>
      '${type.name}_${id}_$size';

  static String _baseForCacheKey(String key) {
    final separator = key.lastIndexOf('_');
    return separator <= 0 ? key : key.substring(0, separator);
  }

  static int keyRevision(String key) =>
      _baseGenerations[_baseForCacheKey(key)] ?? 0;

  static bool _isExpiredNegative(String key) {
    final ts = _negativeCachedAt[key];
    if (ts == null) return false;
    if (DateTime.now().difference(ts) >= _negativeCacheTtl) {
      _removeKey(key);
      return true;
    }
    return false;
  }

  static bool contains(String key) {
    if (_isExpiredNegative(key)) return false;
    return _byteCache.containsKey(key);
  }

  static Uint8List? get(String key) {
    if (_isExpiredNegative(key) || !_byteCache.containsKey(key)) return null;
    final value = _byteCache.remove(key);
    _byteCache[key] = value;
    return value;
  }

  static Object? getProvider(String key) {
    if (_isExpiredNegative(key) || !_providerCache.containsKey(key)) {
      return null;
    }
    final value = _providerCache.remove(key);
    _providerCache[key] = value;
    return value;
  }

  static void setProvider(String key, Object? provider) {
    if (!_byteCache.containsKey(key)) return;
    _providerCache.remove(key);
    _providerCache[key] = provider;
    while (_providerCache.length > _maxEntries) {
      _providerCache.remove(_providerCache.keys.first);
    }
  }

  /// Returns any already-cached provider for ([id], [type]) regardless of
  /// decode size so Hero transitions never flash a placeholder while loading.
  static Object? getAnyProvider(int id, ArtworkKind type) {
    if (id <= 0) return null;
    final prefix = '${type.name}_${id}_';
    for (final entry in _providerCache.entries) {
      if (entry.key.startsWith(prefix) && entry.value != null) {
        return entry.value;
      }
    }
    return null;
  }

  static Future<Uint8List?> load({
    required int id,
    required ArtworkKind type,
    required int size,
    MediaLibrary? audioQuery,
  }) {
    if (id <= 0) return Future.value(null);
    final key = keyFor(id, type, size);
    if (contains(key)) {
      return Future.value(get(key));
    }
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final loadGeneration = _generation;
    final loadKeyGeneration = keyRevision(key);
    late final Future<Uint8List?> future;
    future = () async {
      await _acquireSlot();
      try {
        final query = audioQuery ?? defaultMediaLibrary?.call();
        if (query == null) return null;
        final querySize = size < 160 ? 160 : size;
        final bytes = await query.queryArtwork(
          id,
          type,
          size: querySize,
          quality: 90,
        );
        if (_generation == loadGeneration &&
            keyRevision(key) == loadKeyGeneration) {
          _put(key, bytes);
        }
        return bytes;
      } catch (_) {
        if (_generation == loadGeneration &&
            keyRevision(key) == loadKeyGeneration) {
          _put(key, null);
        }
        return null;
      } finally {
        _releaseSlot();
        if (identical(_inFlight[key], future)) {
          unawaited(_inFlight.remove(key));
        }
      }
    }();
    _inFlight[key] = future;
    return future;
  }

  static void _removeKey(String key) {
    final removed = _byteCache.remove(key);
    if (removed != null) {
      _totalBytes = (_totalBytes - removed.length).clamp(0, _maxTotalBytes * 2);
    }
    _providerCache.remove(key);
    _negativeCachedAt.remove(key);
  }

  static void _put(String key, Uint8List? bytes) {
    if (_byteCache.containsKey(key)) {
      _removeKey(key);
    }
    final incomingBytes = bytes?.length ?? 0;
    if (incomingBytes > _maxTotalBytes) {
      _removeKey(key);
      _negativeCachedAt[key] = DateTime.now();
      return;
    }
    while (_byteCache.isNotEmpty &&
        (_byteCache.length >= _maxEntries ||
            _totalBytes + incomingBytes > _maxTotalBytes)) {
      _removeKey(_byteCache.keys.first);
    }
    _byteCache[key] = bytes;
    _totalBytes += incomingBytes;
    if (bytes == null || bytes.isEmpty) {
      _providerCache[key] = null;
      _negativeCachedAt[key] = DateTime.now();
    } else {
      _providerCache.remove(key);
      _negativeCachedAt.remove(key);
    }
  }

  /// Invalidates all cached sizes for a specific ([id], [type]) pair (e.g. after
  /// tag editing) without clearing unrelated entries.
  static void invalidate(int id, ArtworkKind type) {
    if (id <= 0) return;
    final base = '${type.name}_$id';
    _baseGenerations[base] = (_baseGenerations[base] ?? 0) + 1;
    if (_baseGenerations.length > _maxEntries) {
      _baseGenerations.remove(_baseGenerations.keys.first);
    }
    final prefix = '${base}_';
    final keysToRemove = _byteCache.keys
        .where((k) => k.startsWith(prefix))
        .toList();
    for (final k in keysToRemove) {
      _removeKey(k);
    }
    _inFlight.removeWhere((k, _) => k.startsWith(prefix));
  }

  static void clear() {
    _generation++;
    _byteCache.clear();
    _providerCache.clear();
    _negativeCachedAt.clear();
    _inFlight.clear();
    _totalBytes = 0;
    for (final key in _baseGenerations.keys.toList()) {
      _baseGenerations[key] = (_baseGenerations[key] ?? 0) + 1;
    }
  }
}
