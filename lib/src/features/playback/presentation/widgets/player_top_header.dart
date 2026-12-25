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
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';
import 'package:meloplay/src/shared/media/library/media_library_index.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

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
  if (songModel != null && AppScope.maybe<MediaLibraryIndex>(context) != null) {
    final groups = AppScope.require<MediaLibraryIndex>(context)
        .currentSnapshot
        ?.groupedAlbums;
    if (groups != null) {
      for (final group in groups) {
        if (group.songs.any(
          (song) => song.id == songModel.id && song.data == songModel.data,
        )) {
          Navigator.of(context)
              .pushNamed(AppRouter.albumRoute, arguments: group.album);
          return;
        }
      }
    }
  }
  final homeAlbums = context.read<LibraryBloc>().state.albums;
  final normTitle = albumTitle.toLowerCase();
  AlbumModel? matched;
  if (albumId != null && albumId != 0) {
    final candidates = homeAlbums.where(
      (album) =>
          album.id == albumId && album.album.trim().toLowerCase() == normTitle,
    );
    if (candidates.length == 1) matched = candidates.single;
  }
  final namesakes = homeAlbums.where(
    (album) => album.album.trim().toLowerCase() == normTitle,
  );
  if (matched == null && namesakes.length > 1) return;
  if (namesakes.length == 1) matched ??= namesakes.single;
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
    this.compact = false,
    this.overArtwork = false,
    this.showNowPlayingLabel = true,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool compact;
  final bool overArtwork;
  final bool showNowPlayingLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final fg = overArtwork
        ? AppArtworkColors.foreground
        : colorScheme.onSurface;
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
        ? AppArtworkColors.scrim(0.30)
        : Colors.transparent;

    return Padding(
      padding: compact
          ? const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.xxs,
              AppSpacing.sm,
              0,
            )
          : const EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.xsSm,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
      child: Column(
        children: [
          if (!compact)
            Container(
              width: AppSizing.size36,
              height: AppSizing.barThickness,
              margin: const EdgeInsets.only(bottom: AppSpacing.xsSm),
              decoration: BoxDecoration(
                color: fg.withValues(alpha: overArtwork ? 0.55 : 0.22),
                borderRadius: BorderRadius.circular(AppRadius.xs),
              ),
            ),
          SizedBox(
            height: AppSizing.size48,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: AppSizing.size48,
                    child: IconButton(
                      style: overArtwork
                          ? IconButton.styleFrom(backgroundColor: buttonBg)
                          : null,
                      icon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: AppSizing.size28,
                        color: fg,
                      ),
                      onPressed: () => Navigator.of(context).maybePop(),
                      tooltip: l10n.tr('close'),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxxl,
                  ),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.3,
                    child: SizedBox(
                      height: AppSizing.size48,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap:
                            mediaItem.album != null &&
                                mediaItem.album!.isNotEmpty
                            ? () => _openAlbumFromPlayer(
                                context,
                                mediaItem,
                                songModel,
                              )
                            : null,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (showNowPlayingLabel)
                              Text(
                                l10n.tr('nowPlaying'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: fg.withValues(
                                    alpha: overArtwork ? 0.80 : 0.52,
                                  ),
                                  fontSize: AppSizing.font10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.2,
                                  shadows: textShadows,
                                ),
                              ),
                            if (mediaItem.album != null &&
                                mediaItem.album!.isNotEmpty)
                              MarqueeText(
                                l10n.mediaLabel(mediaItem.album),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: fg.withValues(
                                    alpha: overArtwork ? 0.96 : 0.85,
                                  ),
                                  fontSize: showNowPlayingLabel ? 13 : 16,
                                  fontWeight: FontWeight.w600,
                                  shadows: textShadows,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: IconButton(
                    constraints: const BoxConstraints.tightFor(
                      width: AppSizing.size48,
                      height: AppSizing.size48,
                    ),
                    style: overArtwork
                        ? IconButton.styleFrom(backgroundColor: buttonBg)
                        : null,
                    icon: Icon(
                      Icons.auto_awesome_mosaic_outlined,
                      size: AppSizing.size22,
                      color: fg,
                    ),
                    tooltip: l10n.tr('playerStyle'),
                    onPressed: () => showPlayerStyleSheet(context),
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
