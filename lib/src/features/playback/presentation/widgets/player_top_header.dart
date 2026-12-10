import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_style_sheet.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_track_header.dart';

void _openAlbumFromPlayer(
  BuildContext context,
  MediaItem mediaItem,
  SongModel? songModel,
) {
  final albumId = songModel?.albumId;
  final albumTitle = (songModel?.album ?? mediaItem.album)?.trim();
  if (albumTitle == null ||
      albumTitle.isEmpty ||
      albumTitle.toLowerCase() == '<unknown>') {
    return;
  }
  HapticFeedback.selectionClick();
  final homeAlbums = context.read<LibraryBloc>().state.albums;
  final normTitle = albumTitle.toLowerCase();
  AlbumModel? matched;
  if (albumId != null && albumId != 0) {
    for (final album in homeAlbums) {
      if (album.id == albumId) {
        matched = album;
        break;
      }
    }
  }
  matched ??= homeAlbums.cast<AlbumModel?>().firstWhere(
    (album) => album!.album.trim().toLowerCase() == normTitle,
    orElse: () => null,
  );
  final target =
      matched ??
      AlbumModel({
        '_id': albumId ?? 0,
        'album': albumTitle,
        'artist': songModel?.artist ?? mediaItem.artist,
        'artist_id': songModel?.artistId,
        'numsongs': 0,
      });
  Navigator.of(context).pushNamed(AppRouter.albumRoute, arguments: target);
}

class PlayerTopHeader extends StatelessWidget {
  const PlayerTopHeader({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.showLyrics,
    this.compact = false,
    this.overArtwork = false,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool showLyrics;
  final bool compact;
  final bool overArtwork;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final fg = overArtwork ? Colors.white : colorScheme.onSurface;
    final textShadows = overArtwork
        ? const [
            Shadow(
              color: Color(0x99000000),
              blurRadius: 8,
              offset: Offset(0, 1),
            ),
          ]
        : null;
    final buttonBg = overArtwork
        ? Colors.black.withValues(alpha: 0.30)
        : Colors.transparent;

    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(8, 2, 8, 0)
          : const EdgeInsets.fromLTRB(8, 6, 8, 4),
      child: Column(
        children: [
          if (!compact)
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 6),
              decoration: BoxDecoration(
                color: fg.withValues(alpha: overArtwork ? 0.55 : 0.22),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 44,
                    child: IconButton(
                      style: overArtwork
                          ? IconButton.styleFrom(backgroundColor: buttonBg)
                          : null,
                      icon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 28,
                        color: fg,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: l10n.tr('close'),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 52),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: showLyrics
                        ? [
                            MarqueeText(
                              mediaItem.title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: fg,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                shadows: textShadows,
                              ),
                            ),
                            if (mediaItem.artist != null &&
                                mediaItem.artist!.isNotEmpty)
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => openArtistFromPlayer(
                                  context,
                                  mediaItem,
                                  songModel,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  child: MarqueeText(
                                    mediaItem.artist!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: fg.withValues(alpha: 0.68),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      shadows: textShadows,
                                    ),
                                  ),
                                ),
                              ),
                          ]
                        : [
                            Text(
                              l10n.tr('nowPlaying'),
                              style: TextStyle(
                                color: fg.withValues(
                                  alpha: overArtwork ? 0.80 : 0.52,
                                ),
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                                shadows: textShadows,
                              ),
                            ),
                            if (mediaItem.album != null &&
                                mediaItem.album!.isNotEmpty)
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _openAlbumFromPlayer(
                                  context,
                                  mediaItem,
                                  songModel,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 1,
                                  ),
                                  child: MarqueeText(
                                    mediaItem.album!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: fg.withValues(
                                        alpha: overArtwork ? 0.96 : 0.85,
                                      ),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      shadows: textShadows,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: SizedBox(
                    width: 44,
                    child: IconButton(
                      style: overArtwork
                          ? IconButton.styleFrom(backgroundColor: buttonBg)
                          : null,
                      icon: Icon(
                        Icons.auto_awesome_mosaic_outlined,
                        size: 22,
                        color: fg,
                      ),
                      onPressed: () => showPlayerStyleSheet(context),
                      tooltip: l10n.tr('playerStyle'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
