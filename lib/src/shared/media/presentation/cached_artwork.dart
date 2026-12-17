import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Bounded in-memory LRU cache storing both raw bytes and stable [MemoryImage]
/// providers so Flutter's [ImageCache] never re-decodes or blinks on rebuilds.
class ArtworkMemoryCache {
  ArtworkMemoryCache._();

  static const int _maxEntries = 300;
  static const int _maxTotalBytes = 24 * 1024 * 1024;
  static const Duration _negativeCacheTtl = Duration(seconds: 30);
  static const int _maxConcurrentLoads = 6;
  static int _activeLoads = 0;
  static int _generation = 0;
  static int _totalBytes = 0;
  static final Queue<Completer<void>> _waitQueue = Queue<Completer<void>>();
  static final LinkedHashMap<String, Uint8List?> _byteCache =
      LinkedHashMap<String, Uint8List?>();
  static final LinkedHashMap<String, ImageProvider?> _providerCache =
      LinkedHashMap<String, ImageProvider?>();
  static final Map<String, DateTime> _negativeCachedAt = {};
  static final Map<String, Future<Uint8List?>> _inFlight = {};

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

  static ImageProvider? getProvider(String key) {
    if (_isExpiredNegative(key) || !_providerCache.containsKey(key)) {
      return null;
    }
    final value = _providerCache.remove(key);
    _providerCache[key] = value;
    return value;
  }

  /// Returns any already-cached [ImageProvider] for ([id], [type]) regardless
  /// of decode size so Hero transitions never flash a placeholder while loading.
  static ImageProvider? getAnyProvider(int id, ArtworkKind type) {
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
    late final Future<Uint8List?> future;
    future = () async {
      await _acquireSlot();
      try {
        final query = audioQuery ?? sl<MediaLibrary>();
        final querySize = size < 160 ? 160 : size;
        final bytes = await query.queryArtwork(
          id,
          type,
          size: querySize,
          quality: 90,
        );
        if (_generation == loadGeneration) {
          _put(key, bytes, size);
        }
        return bytes;
      } catch (_) {
        if (_generation == loadGeneration) {
          _put(key, null, size);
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

  static void _put(String key, Uint8List? bytes, int decodeSize) {
    if (_byteCache.containsKey(key)) {
      _removeKey(key);
    }
    final incomingBytes = bytes?.length ?? 0;
    while (_byteCache.isNotEmpty &&
        (_byteCache.length >= _maxEntries ||
            _totalBytes + incomingBytes > _maxTotalBytes)) {
      _removeKey(_byteCache.keys.first);
    }
    final targetDecodeWidth = decodeSize < 128 ? 128 : decodeSize;
    _byteCache[key] = bytes;
    _totalBytes += incomingBytes;
    if (bytes == null || bytes.isEmpty) {
      _providerCache[key] = null;
      _negativeCachedAt[key] = DateTime.now();
    } else {
      _providerCache[key] = ResizeImage(
        MemoryImage(bytes),
        width: targetDecodeWidth,
      );
      _negativeCachedAt.remove(key);
    }
  }

  /// Invalidates all cached sizes for a specific ([id], [type]) pair (e.g. after
  /// tag editing) without clearing unrelated entries.
  static void invalidate(int id, ArtworkKind type) {
    if (id <= 0) return;
    _generation++;
    final prefix = '${type.name}_${id}_';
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
  }
}

/// Fast, blink-free LRU-cached artwork thumbnail widget.
class CachedArtwork extends StatefulWidget {
  const CachedArtwork({
    super.key,
    required this.id,
    this.type = ArtworkKind.album,
    this.fallbackAudioId,
    this.size = 48,
    this.decodeSize = 128,
    this.borderRadius = 10,
    this.placeholderIcon = Icons.music_note_rounded,
    this.fit = BoxFit.cover,
  });

  final int id;
  final ArtworkKind type;
  final int? fallbackAudioId;
  final double? size;
  final int decodeSize;
  final double borderRadius;
  final IconData placeholderIcon;
  final BoxFit fit;

  @override
  State<CachedArtwork> createState() => _CachedArtworkState();
}

class _CachedArtworkState extends State<CachedArtwork> {
  ImageProvider? _provider;

  String get _cacheKey =>
      ArtworkMemoryCache.keyFor(widget.id, widget.type, widget.decodeSize);

  @override
  void initState() {
    super.initState();
    _resolveArtwork();
  }

  @override
  void didUpdateWidget(CachedArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id ||
        oldWidget.type != widget.type ||
        oldWidget.fallbackAudioId != widget.fallbackAudioId ||
        oldWidget.decodeSize != widget.decodeSize) {
      _resolveArtwork();
    }
  }

  void _resolveArtwork() {
    if (ArtworkMemoryCache.contains(_cacheKey)) {
      final cached = ArtworkMemoryCache.getProvider(_cacheKey);
      if (cached != null) {
        _provider = cached;
        return;
      }
    }

    // Reuse any already-cached resolution immediately so Hero transitions and
    // detail pages never flash a placeholder icon while loading.
    final anyCached = ArtworkMemoryCache.getAnyProvider(widget.id, widget.type);
    if (anyCached != null) {
      _provider = anyCached;
    }

    // Keep previous image visible (gapless) while fetching next artwork to prevent blinking
    final keySnapshot = _cacheKey;
    ArtworkMemoryCache.load(
      id: widget.id,
      type: widget.type,
      size: widget.decodeSize,
    ).then((bytes) async {
      if (!mounted || _cacheKey != keySnapshot) return;
      var nextProvider = ArtworkMemoryCache.getProvider(keySnapshot);
      if (nextProvider == null &&
          widget.fallbackAudioId != null &&
          widget.fallbackAudioId! > 0 &&
          widget.type != ArtworkKind.audio) {
        await ArtworkMemoryCache.load(
          id: widget.fallbackAudioId!,
          type: ArtworkKind.audio,
          size: widget.decodeSize,
        );
        if (!mounted || _cacheKey != keySnapshot) return;
        nextProvider = ArtworkMemoryCache.getProvider(
          ArtworkMemoryCache.keyFor(
            widget.fallbackAudioId!,
            ArtworkKind.audio,
            widget.decodeSize,
          ),
        );
      }
      if (nextProvider != _provider) {
        setState(() => _provider = nextProvider);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final boxSize = widget.size;

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        width: boxSize ?? double.infinity,
        height: boxSize ?? double.infinity,
        child: _provider != null
            ? Image(
                image: _provider!,
                width: boxSize ?? double.infinity,
                height: boxSize ?? double.infinity,
                fit: widget.fit,
                gaplessPlayback: true,
                filterQuality: (boxSize == null || boxSize >= 120)
                    ? FilterQuality.high
                    : FilterQuality.medium,
              )
            : DecoratedBox(
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.55,
                  ),
                ),
                child: Icon(
                  widget.placeholderIcon,
                  size: (boxSize ?? 96) * 0.45,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }
}
