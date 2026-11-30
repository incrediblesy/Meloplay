import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/shared/cached_artwork.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';
import 'package:meloplay/src/core/shared/play_shuffle_bar.dart';
import 'package:on_audio_query/on_audio_query.dart';

/// Shared hero header for Album, Artist, and collection detail screens.
class MediaCollectionHeader extends StatelessWidget {
  const MediaCollectionHeader({
    super.key,
    required this.id,
    required this.artworkType,
    required this.heroTag,
    required this.title,
    required this.subtitle,
    required this.songs,
    this.artworkSize = 200,
    this.isCircular = false,
    this.placeholderIcon = Icons.album_rounded,
  });

  final int id;
  final ArtworkType artworkType;
  final String heroTag;
  final String title;
  final String subtitle;
  final List<SongModel> songs;
  final double artworkSize;
  final bool isCircular;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = isCircular ? artworkSize / 2 : 20.0;

    final artwork = CachedArtwork(
      id: id,
      type: artworkType,
      size: artworkSize,
      decodeSize: (artworkSize * 3).round().clamp(512, 900),
      borderRadius: isCircular ? 0 : radius,
      placeholderIcon: placeholderIcon,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        children: [
          Container(
            width: artworkSize,
            height: artworkSize,
            decoration: BoxDecoration(
              shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: isCircular ? null : BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Hero(
              tag: heroTag,
              child: isCircular ? ClipOval(child: artwork) : artwork,
            ),
          ),
          const SizedBox(height: 18),
          MarqueeText(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          MarqueeText(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              color: colorScheme.onSurface.withValues(alpha: 0.64),
            ),
          ),
          if (songs.isNotEmpty) ...[
            const SizedBox(height: 18),
            PlayShuffleBar(
              songs: songs,
              playLabel: AppLocalizations.of(context).tr('play'),
            ),
          ],
        ],
      ),
    );
  }
}
