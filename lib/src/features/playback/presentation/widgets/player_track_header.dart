import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/animated_favorite_button.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';

void openArtistFromPlayer(
  BuildContext context,
  MediaItem mediaItem,
  SongModel? songModel,
) {
  final artistId = songModel?.artistId;
  final artistName = (songModel?.artist ?? mediaItem.artist)?.trim();
  if (artistName == null ||
      artistName.isEmpty ||
      artistName.toLowerCase() == '<unknown>') {
    return;
  }
  HapticFeedback.selectionClick();
  final homeArtists = context.read<LibraryBloc>().state.artists;
  final normName = artistName.toLowerCase();
  ArtistModel? matched;
  if (artistId != null && artistId != 0) {
    for (final artist in homeArtists) {
      if (artist.id == artistId) {
        matched = artist;
        break;
      }
    }
  }
  matched ??= homeArtists.cast<ArtistModel?>().firstWhere(
    (artist) => artist!.artist.trim().toLowerCase() == normName,
    orElse: () => null,
  );
  final target =
      matched ?? ArtistModel({'_id': artistId ?? 0, 'artist': artistName});
  Navigator.of(context).pushNamed(AppRouter.artistRoute, arguments: target);
}

class PlayerTrackHeader extends StatelessWidget {
  const PlayerTrackHeader({
    super.key,
    required this.mediaItem,
    required this.songModel,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final ext = songModel?.fileExtension.toUpperCase();
    final kbps = songModel?.bitrateKbps;
    final qualityParts = <String>[
      if (ext != null && ext.isNotEmpty) ext,
      if (kbps != null) '$kbps kbps',
    ];
    final qualityLabel = qualityParts.join(' • ');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.centerLeft,
              children: [...previousChildren, ?currentChild],
            ),
            child: Column(
              key: ValueKey(mediaItem.id),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MarqueeText(
                  mediaItem.title,
                  style: TextStyle(
                    fontSize: 19,
                    height: 1.2,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Flexible(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () =>
                            openArtistFromPlayer(context, mediaItem, songModel),
                        child: MarqueeText(
                          mediaItem.artist ??
                              AppLocalizations.of(context).tr('unknownArtist'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: colorScheme.onSurface.withValues(
                              alpha: 0.64,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (qualityLabel.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          qualityLabel,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        StreamBuilder<Set<String>>(
          stream: context.read<SongBloc>().favoritesStream,
          builder: (context, _) {
            return BlocBuilder<SongBloc, SongState>(
              builder: (context, state) {
                return AnimatedFavoriteButton(
                  isFavorite: context.read<SongBloc>().isFavorite(mediaItem.id),
                  mediaItem: mediaItem,
                );
              },
            );
          },
        ),
      ],
    );
  }
}
