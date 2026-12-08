import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/shared/layout/marquee_text.dart';
import 'package:meloplay/src/core/shared/sheets/up_next_sheet.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_track_header.dart';

void _openAlbumFromPlayer(
  BuildContext context,
  MediaItem mediaItem,
  SongModel? songModel,
) {
  final albumId = songModel?.albumId;
  final albumTitle = songModel?.album ?? mediaItem.album;
  if (albumId == null ||
      albumId <= 0 ||
      albumTitle == null ||
      albumTitle.isEmpty) {
    return;
  }
  HapticFeedback.selectionClick();
  final homeAlbums = context.read<HomeBloc>().state.albums;
  AlbumModel? matched;
  for (final album in homeAlbums) {
    if (album.id == albumId) {
      matched = album;
      break;
    }
  }
  final target =
      matched ??
      AlbumModel({
        '_id': albumId,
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
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool showLyrics;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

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
                color: colorScheme.onSurface.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          Row(
            children: [
              SizedBox(
                width: 48,
                child: IconButton(
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 30,
                    color: colorScheme.onSurface,
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: l10n.tr('close'),
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: showLyrics
                      ? [
                          MarqueeText(
                            mediaItem.title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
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
                                    color: colorScheme.onSurface.withValues(
                                      alpha: 0.62,
                                    ),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                        ]
                      : [
                          Text(
                            l10n.tr('nowPlaying'),
                            style: TextStyle(
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.52,
                              ),
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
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
                                    color: colorScheme.onSurface.withValues(
                                      alpha: 0.85,
                                    ),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                ),
              ),
              SizedBox(
                width: 48,
                child: IconButton(
                  icon: Icon(
                    Icons.queue_music_rounded,
                    color: colorScheme.onSurface,
                  ),
                  onPressed: () => showUpNextSheet(context),
                  tooltip: l10n.tr('upNext'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
