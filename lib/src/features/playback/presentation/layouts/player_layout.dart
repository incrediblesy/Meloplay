import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/presentation/widgets/player_top_header.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

import 'artwork_player_body.dart';
import 'minimal_player_body.dart';

import 'package:meloplay/src/features/playback/presentation/widgets/player_lyrics_builder.dart';

class PlayerLayout extends StatelessWidget {
  const PlayerLayout({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.screenHeight,
    required this.showLyrics,
    required this.isLandscape,
    required this.onToggleLyrics,
    this.style = PlayerStyle.classic,
    this.immersiveArtwork = false,
    this.immersiveSurface,
    this.overArtwork = false,
    this.lyricsBuilder,
  });

  static const _speedOptions = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  final MediaItem mediaItem;
  final SongModel? songModel;
  final double screenHeight;
  final bool showLyrics;
  final bool isLandscape;
  final PlayerStyle style;
  final bool immersiveArtwork;
  final Color? immersiveSurface;
  final bool overArtwork;
  final VoidCallback onToggleLyrics;
  final PlayerLyricsBuilder? lyricsBuilder;

  @override
  Widget build(BuildContext context) {
    final header = Padding(
      padding: EdgeInsets.only(top: MediaQuery.viewPaddingOf(context).top),
      child: PlayerTopHeader(
        mediaItem: mediaItem,
        songModel: songModel,
        compact: isLandscape,
        overArtwork: overArtwork,
        showNowPlayingLabel: style != PlayerStyle.minimal,
      ),
    );
    if (style == PlayerStyle.minimal) {
      return Column(
        children: [
          header,
          Expanded(
            child: MinimalPlayerBody(
              lyricsBuilder: lyricsBuilder,
              mediaItem: mediaItem,
              song: songModel,
              showLyrics: showLyrics,
              onToggleLyrics: onToggleLyrics,
              speedOptions: _speedOptions,
            ),
          ),
        ],
      );
    }
    return ArtworkPlayerBody(
      lyricsBuilder: lyricsBuilder,
      header: header,
      mediaItem: mediaItem,
      songModel: songModel,
      screenHeight: screenHeight,
      showLyrics: showLyrics,
      isLandscape: isLandscape,
      style: style,
      immersiveArtwork: immersiveArtwork,
      immersiveSurface: immersiveSurface,
      onToggleLyrics: onToggleLyrics,
      speedOptions: _speedOptions,
    );
  }
}
