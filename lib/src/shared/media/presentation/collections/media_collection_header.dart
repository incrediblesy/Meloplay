import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';
import 'package:meloplay/src/app/widgets/songs/play_shuffle_bar.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

/// Formats total runtime across [songs] as a concise localized label.
String formatTotalRuntime(List<SongModel> songs, AppLocalizations l10n) {
  final totalMs = songs.fold<int>(0, (sum, s) => sum + (s.duration ?? 0));
  if (totalMs <= 0) return '';
  final totalMinutes = (totalMs / 60000).round();
  if (totalMinutes < 1) {
    final secs = (totalMs / 1000).round();
    return '$secs ${l10n.tr('secShort')}';
  }
  final hours = totalMinutes ~/ 60;
  final mins = totalMinutes % 60;
  if (hours == 0) return '$mins ${l10n.tr('minShort')}';
  if (mins == 0) return '$hours ${l10n.tr('hrShort')}';
  return '$hours ${l10n.tr('hrShort')} $mins ${l10n.tr('minShort')}';
}

/// Builds a subtle palette-tinted top gradient shared by `PlayerPage` and
/// collection detail screens (`AlbumPage`, `ArtistPage`, `GenrePage`, etc.).
LinearGradient buildCollectionAmbientGradient(
  BuildContext context,
  Color? ambientColor, {
  double darkMidStop = 0.38,
  double lightMidStop = 0.36,
}) {
  if (ambientColor == null) {
    return ThemeColors.gradient(context);
  }
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final isAmoled = ThemeColors.isAmoled(context);
  if (isDark) {
    final base = isAmoled ? const Color(0xFF000000) : const Color(0xFF0B0B10);
    final bottom = isAmoled ? const Color(0xFF000000) : const Color(0xFF08080C);
    final topTint = Color.alphaBlend(
      ambientColor.withValues(alpha: isAmoled ? 0.22 : 0.34),
      isAmoled ? const Color(0xFF050508) : const Color(0xFF0E0E14),
    );
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0.0, darkMidStop, 1.0],
      colors: [topTint, base, bottom],
    );
  }
  final topTint = Color.alphaBlend(
    ambientColor.withValues(alpha: 0.16),
    const Color(0xFFF6F7FB),
  );
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, lightMidStop, 1.0],
    colors: [topTint, const Color(0xFFFAFAFC), const Color(0xFFFFFFFF)],
  );
}

/// Shared hero header for Album, Artist, and collection detail screens.
class MediaCollectionHeader extends StatelessWidget {
  const MediaCollectionHeader({
    super.key,
    required this.id,
    required this.artworkKind,
    required this.heroTag,
    required this.title,
    required this.subtitle,
    required this.songs,
    this.artworkSize = 172,
    this.isCircular = false,
    this.placeholderIcon = Icons.album_rounded,
    this.ambientColor,
  });

  final int id;
  final ArtworkKind artworkKind;
  final String heroTag;
  final String title;
  final String subtitle;
  final List<SongModel> songs;
  final double artworkSize;
  final bool isCircular;
  final IconData placeholderIcon;
  final Color? ambientColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenSize = MediaQuery.sizeOf(context);
    final isLandscape =
        screenSize.width > screenSize.height && screenSize.width >= 560;
    final effectiveArtworkSize = isLandscape
        ? math.min(artworkSize, 136.0)
        : artworkSize;
    final radius = isCircular
        ? effectiveArtworkSize / 2
        : AppRadius.artworkLarge;

    final artwork = CachedArtwork(
      id: id,
      type: artworkKind,
      size: effectiveArtworkSize,
      decodeSize: 512,
      borderRadius: isCircular ? 0 : radius,
      placeholderIcon: placeholderIcon,
    );

    final artworkBox = Container(
      width: effectiveArtworkSize,
      height: effectiveArtworkSize,
      decoration: BoxDecoration(
        shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircular ? null : BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: (ambientColor ?? AppArtworkColors.background).withValues(
              alpha: isDark ? 0.30 : 0.12,
            ),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Hero(
        tag: heroTag,
        child: isCircular ? ClipOval(child: artwork) : artwork,
      ),
    );

    if (isLandscape) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lgSm,
          AppSpacing.sm,
          AppSpacing.lgSm,
          AppSpacing.md,
        ),
        child: Row(
          children: [
            artworkBox,
            const SizedBox(width: AppSpacing.lgSm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  MarqueeText(
                    title,
                    style: TextStyle(
                      fontSize: AppSizing.font20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.tiny),
                  MarqueeText(
                    subtitle,
                    style: TextStyle(
                      fontSize: AppSizing.font13,
                      color: colorScheme.onSurface.withValues(alpha: 0.64),
                    ),
                  ),
                  if (songs.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.mdSm),
                    PlayShuffleBar(
                      songs: songs,
                      playLabel: AppLocalizations.of(context).tr('play'),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lgSm,
        AppSpacing.xs,
        AppSpacing.lgSm,
        AppSpacing.mdSm,
      ),
      child: Column(
        children: [
          artworkBox,
          const SizedBox(height: AppSpacing.mdSm),
          MarqueeText(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppSizing.font20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: AppSpacing.tiny),
          MarqueeText(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: AppSizing.font13,
              color: colorScheme.onSurface.withValues(alpha: 0.64),
            ),
          ),
          if (songs.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.mdSm),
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
