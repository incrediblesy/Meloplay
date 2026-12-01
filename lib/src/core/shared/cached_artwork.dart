import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/media/media_library.dart';

/// Bounded in-memory LRU cache storing both raw bytes and stable [MemoryImage]
/// providers so Flutter's [ImageCache] never re-decodes or blinks on rebuilds.
class ArtworkMemoryCache {
  ArtworkMemoryCache._();

  static const int _maxEntries = 300;
  static const int _maxConcurrentLoads = 6;
  static int _activeLoads = 0;
  static final Queue<Completer<void>> _waitQueue = Queue<Completer<void>>();
  static final LinkedHashMap<String, Uint8List?> _byteCache =
      LinkedHashMap<String, Uint8List?>();
  static final LinkedHashMap<String, ImageProvider?> _providerCache =
      LinkedHashMap<String, ImageProvider?>();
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

  static String keyFor(int id, ArtworkType type, int size) =>
      '${type.name}_${id}_$size';

  static bool contains(String key) => _byteCache.containsKey(key);

  static Uint8List? get(String key) {
    if (!_byteCache.containsKey(key)) return null;
    final value = _byteCache.remove(key);
    _byteCache[key] = value;
    return value;
  }

  static ImageProvider? getProvider(String key) {
    if (!_providerCache.containsKey(key)) return null;
    final value = _providerCache.remove(key);
    _providerCache[key] = value;
    return value;
  }

  /// Returns any already-cached [ImageProvider] for ([id], [type]) regardless
  /// of decode size so Hero transitions never flash a placeholder while loading.
  static ImageProvider? getAnyProvider(int id, ArtworkType type) {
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
    required ArtworkType type,
    required int size,
    OnAudioQuery? audioQuery,
  }) {
    if (id <= 0) return Future.value(null);
    final key = keyFor(id, type, size);
    if (_byteCache.containsKey(key)) {
      return Future.value(get(key));
    }
    return _inFlight.putIfAbsent(key, () async {
      await _acquireSlot();
      try {
        final query = audioQuery ?? sl<OnAudioQuery>();
        final querySize = size < 160 ? 160 : size;
        final bytes = await query.queryArtwork(
          id,
          type,
          size: querySize,
          quality: 90,
        );
        _put(key, bytes, size);
        return bytes;
      } catch (_) {
        _put(key, null, size);
        return null;
      } finally {
        _releaseSlot();
        unawaited(_inFlight.remove(key));
      }
    });
  }

  static void _put(String key, Uint8List? bytes, int decodeSize) {
    if (_byteCache.length >= _maxEntries) {
      final oldest = _byteCache.keys.first;
      _byteCache.remove(oldest);
      _providerCache.remove(oldest);
    }
    final targetDecodeWidth = decodeSize < 128 ? 128 : decodeSize;
    _byteCache[key] = bytes;
    _providerCache[key] = (bytes != null && bytes.isNotEmpty)
        ? ResizeImage(MemoryImage(bytes), width: targetDecodeWidth)
        : null;
  }

  static void clear() {
    _byteCache.clear();
    _providerCache.clear();
    _inFlight.clear();
  }
}

/// Fast, blink-free LRU-cached artwork thumbnail widget.
class CachedArtwork extends StatefulWidget {
  const CachedArtwork({
    super.key,
    required this.id,
    this.type = ArtworkType.ALBUM,
    this.fallbackAudioId,
    this.size = 48,
    this.decodeSize = 128,
    this.borderRadius = 10,
    this.placeholderIcon = Icons.music_note_rounded,
  });

  final int id;
  final ArtworkType type;
  final int? fallbackAudioId;
  final double? size;
  final int decodeSize;
  final double borderRadius;
  final IconData placeholderIcon;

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
          widget.type != ArtworkType.AUDIO) {
        await ArtworkMemoryCache.load(
          id: widget.fallbackAudioId!,
          type: ArtworkType.AUDIO,
          size: widget.decodeSize,
        );
        if (!mounted || _cacheKey != keySnapshot) return;
        nextProvider = ArtworkMemoryCache.getProvider(
          ArtworkMemoryCache.keyFor(
            widget.fallbackAudioId!,
            ArtworkType.AUDIO,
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
                fit: BoxFit.cover,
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
