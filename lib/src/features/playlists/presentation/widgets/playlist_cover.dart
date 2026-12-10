import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Displays a playlist's persistent custom cover image, an automatic 2x2
/// artwork collage from [songs], a single cover, or a tonal fallback icon.
class PlaylistCoverWidget extends StatelessWidget {
  const PlaylistCoverWidget({
    super.key,
    this.coverPath,
    this.songs = const [],
    this.isSmart = false,
    this.size = 48,
    this.borderRadius = AppRadius.md,
  });

  final String? coverPath;
  final List<SongModel> songs;
  final bool isSmart;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final path = coverPath;
    if (path != null && path.isNotEmpty) {
      final file = File(path);
      if (file.existsSync()) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: Image.file(
            file,
            width: size,
            height: size,
            fit: BoxFit.cover,
            cacheWidth: (size * 2).round(),
            cacheHeight: (size * 2).round(),
            errorBuilder: (_, _, _) => _fallback(colorScheme),
          ),
        );
      }
    }

    final distinctAlbumSongs = <SongModel>[];
    final seenAlbums = <int>{};
    for (final s in songs) {
      final key = (s.albumId != null && s.albumId! > 0) ? s.albumId! : s.id;
      if (seenAlbums.add(key)) {
        distinctAlbumSongs.add(s);
        if (distinctAlbumSongs.length == 4) break;
      }
    }

    if (distinctAlbumSongs.length >= 4) {
      final half = size / 2;
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: SizedBox(
          width: size,
          height: size,
          child: Column(
            children: [
              Row(
                children: [
                  CachedArtwork(
                    id: distinctAlbumSongs[0].id,
                    type: ArtworkKind.audio,
                    size: half,
                    decodeSize: 128,
                    borderRadius: 0,
                  ),
                  CachedArtwork(
                    id: distinctAlbumSongs[1].id,
                    type: ArtworkKind.audio,
                    size: half,
                    decodeSize: 128,
                    borderRadius: 0,
                  ),
                ],
              ),
              Row(
                children: [
                  CachedArtwork(
                    id: distinctAlbumSongs[2].id,
                    type: ArtworkKind.audio,
                    size: half,
                    decodeSize: 128,
                    borderRadius: 0,
                  ),
                  CachedArtwork(
                    id: distinctAlbumSongs[3].id,
                    type: ArtworkKind.audio,
                    size: half,
                    decodeSize: 128,
                    borderRadius: 0,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (distinctAlbumSongs.isNotEmpty) {
      return CachedArtwork(
        id: distinctAlbumSongs.first.id,
        type: ArtworkKind.audio,
        size: size,
        decodeSize: (size * 2).round(),
        borderRadius: borderRadius,
      );
    }

    return _fallback(colorScheme);
  }

  Widget _fallback(ColorScheme colorScheme) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      child: Icon(
        isSmart ? Icons.auto_awesome_rounded : Icons.playlist_play_rounded,
        color: colorScheme.primary,
        size: size * 0.48,
      ),
    );
  }
}
