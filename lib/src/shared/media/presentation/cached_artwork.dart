import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/artwork/artwork_memory_cache.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

export 'package:meloplay/src/shared/media/artwork/artwork_memory_cache.dart';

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
  int _resolvedKeyRevision = -1;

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

  ImageProvider _providerFor(String key, Uint8List bytes, int decodeSize) {
    final cached = ArtworkMemoryCache.getProvider(key);
    if (cached is ImageProvider) return cached;
    final provider = ResizeImage(
      MemoryImage(bytes),
      width: decodeSize < 128 ? 128 : decodeSize,
    );
    ArtworkMemoryCache.setProvider(key, provider);
    return provider;
  }

  void _resolveArtwork() {
    final keySnapshot = _cacheKey;
    final keyRevision = ArtworkMemoryCache.keyRevision(keySnapshot);
    _resolvedKeyRevision = keyRevision;
    if (ArtworkMemoryCache.contains(keySnapshot)) {
      final cached = ArtworkMemoryCache.getProvider(keySnapshot);
      if (cached is ImageProvider) {
        _provider = cached;
        return;
      }
      final cachedBytes = ArtworkMemoryCache.get(keySnapshot);
      if (cachedBytes != null && cachedBytes.isNotEmpty) {
        _provider = _providerFor(keySnapshot, cachedBytes, widget.decodeSize);
        return;
      }
    }

    // Reuse any already-cached resolution immediately so Hero transitions and
    // detail pages never flash a placeholder icon while loading.
    final anyCached = ArtworkMemoryCache.getAnyProvider(widget.id, widget.type);
    if (anyCached is ImageProvider) {
      _provider = anyCached;
    }

    // Keep previous image visible (gapless) while fetching next artwork to prevent blinking
    ArtworkMemoryCache.load(
      id: widget.id,
      type: widget.type,
      size: widget.decodeSize,
    ).then((bytes) async {
      if (!mounted ||
          _cacheKey != keySnapshot ||
          ArtworkMemoryCache.keyRevision(keySnapshot) != keyRevision) {
        return;
      }
      ImageProvider? nextProvider;
      final cachedProvider = ArtworkMemoryCache.getProvider(keySnapshot);
      if (cachedProvider is ImageProvider) {
        nextProvider = cachedProvider;
      }
      if (nextProvider == null && bytes != null && bytes.isNotEmpty) {
        nextProvider = _providerFor(keySnapshot, bytes, widget.decodeSize);
      }
      if (nextProvider == null &&
          widget.fallbackAudioId != null &&
          widget.fallbackAudioId! > 0 &&
          widget.type != ArtworkKind.audio) {
        final fallbackBytes = await ArtworkMemoryCache.load(
          id: widget.fallbackAudioId!,
          type: ArtworkKind.audio,
          size: widget.decodeSize,
        );
        if (!mounted ||
            _cacheKey != keySnapshot ||
            ArtworkMemoryCache.keyRevision(keySnapshot) != keyRevision) {
          return;
        }
        final fallbackKey = ArtworkMemoryCache.keyFor(
          widget.fallbackAudioId!,
          ArtworkKind.audio,
          widget.decodeSize,
        );
        ImageProvider? fallbackProvider;
        final cachedFallback = ArtworkMemoryCache.getProvider(fallbackKey);
        if (cachedFallback is ImageProvider) {
          fallbackProvider = cachedFallback;
        }
        if (fallbackProvider == null &&
            fallbackBytes != null &&
            fallbackBytes.isNotEmpty) {
          fallbackProvider = _providerFor(
            fallbackKey,
            fallbackBytes,
            widget.decodeSize,
          );
        }
        nextProvider = fallbackProvider;
      }
      if (nextProvider != null && nextProvider != _provider) {
        setState(() => _provider = nextProvider);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (ArtworkMemoryCache.keyRevision(_cacheKey) != _resolvedKeyRevision) {
      _resolveArtwork();
    }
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
