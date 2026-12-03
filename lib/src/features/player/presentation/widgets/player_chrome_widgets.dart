import 'package:audio_service/audio_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/router/app_router.dart';
import 'package:meloplay/src/core/services/app_storage.dart';
import 'package:meloplay/src/core/services/hive_box.dart';
import 'package:meloplay/src/core/shared/buttons/animated_favorite_button.dart';
import 'package:meloplay/src/core/shared/buttons/next_button.dart';
import 'package:meloplay/src/core/shared/buttons/play_pause_button.dart';
import 'package:meloplay/src/core/shared/buttons/previous_button.dart';
import 'package:meloplay/src/core/shared/buttons/repeat_button.dart';
import 'package:meloplay/src/core/shared/buttons/shuffle_button.dart';
import 'package:meloplay/src/core/shared/marquee_text.dart';
import 'package:meloplay/src/core/shared/sleep_timer_dialog.dart';
import 'package:meloplay/src/core/shared/track_info_sheet.dart';
import 'package:meloplay/src/core/shared/up_next_sheet.dart';
import 'package:meloplay/src/core/theme/theme_colors.dart';
import 'package:meloplay/src/features/config/bloc/equalizer/equalizer_cubit.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/features/player/bloc/player/player_bloc.dart';
import 'package:meloplay/src/features/player/presentation/widgets/playback_speed_sheet.dart';
import 'package:meloplay/src/features/player/presentation/widgets/player_dock_action.dart';
import 'package:meloplay/src/features/playlists/bloc/song/song_bloc.dart';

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

void _openArtistFromPlayer(
  BuildContext context,
  MediaItem mediaItem,
  SongModel? songModel,
) {
  final artistId = songModel?.artistId;
  final artistName = songModel?.artist ?? mediaItem.artist;
  if (artistId == null ||
      artistId <= 0 ||
      artistName == null ||
      artistName.isEmpty ||
      artistName == '<unknown>') {
    return;
  }
  HapticFeedback.selectionClick();
  final homeArtists = context.read<HomeBloc>().state.artists;
  ArtistModel? matched;
  for (final artist in homeArtists) {
    if (artist.id == artistId) {
      matched = artist;
      break;
    }
  }
  final target =
      matched ?? ArtistModel({'_id': artistId, 'artist': artistName});
  Navigator.of(context).pushNamed(AppRouter.artistRoute, arguments: target);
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
                              onTap: () => _openArtistFromPlayer(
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
                        onTap: () => _openArtistFromPlayer(
                          context,
                          mediaItem,
                          songModel,
                        ),
                        child: MarqueeText(
                          mediaItem.artist ?? 'Unknown Artist',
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

class PlayerControlsRow extends StatelessWidget {
  const PlayerControlsRow({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const SizedBox(
          width: 44,
          height: 44,
          child: Center(child: ShuffleButton()),
        ),
        const SizedBox(
          width: 44,
          height: 44,
          child: Center(child: PreviousButton()),
        ),
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary,
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withValues(alpha: 0.34),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Center(
            child: PlayPauseButton(width: 26, color: colorScheme.onPrimary),
          ),
        ),
        const SizedBox(
          width: 44,
          height: 44,
          child: Center(child: NextButton()),
        ),
        const SizedBox(
          width: 44,
          height: 44,
          child: Center(child: RepeatButton()),
        ),
      ],
    );
  }
}

class PlayerUtilityDock extends StatelessWidget {
  const PlayerUtilityDock({
    super.key,
    required this.mediaItem,
    required this.songModel,
    required this.showLyrics,
    required this.speedOptions,
    required this.onToggleLyrics,
  });

  final MediaItem mediaItem;
  final SongModel? songModel;
  final bool showLyrics;
  final List<double> speedOptions;
  final VoidCallback onToggleLyrics;

  bool _isEqEnabled(EqualizerState eqState) {
    if (eqState.status == EqualizerStatus.loaded) return eqState.enabled;
    if (sl.isRegistered<AppStorage>()) {
      return sl<AppStorage>().getValue<bool>(
        HiveBox.equalizerEnabledKey,
        defaultValue: false,
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: ThemeColors.cardSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeColors.borderColor(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: PlayerDockAction(
              icon: showLyrics ? Icons.lyrics_rounded : Icons.lyrics_outlined,
              label: l10n.tr('lyrics'),
              isActive: showLyrics,
              onTap: () {
                HapticFeedback.selectionClick();
                onToggleLyrics();
              },
            ),
          ),
          Expanded(
            child: BlocSelector<PlayerBloc, PlayerState, double>(
              selector: (state) => state.speed,
              builder: (context, speed) {
                return PlayerDockAction(
                  icon: Icons.speed_rounded,
                  label: speed == 1.0 ? '1x' : '${speed}x',
                  isActive: speed != 1.0,
                  onTap: () => showPlaybackSpeedSheet(
                    context,
                    currentSpeed: speed,
                    speedOptions: speedOptions,
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: BlocBuilder<EqualizerCubit, EqualizerState>(
              builder: (context, eqState) {
                final isEqActive = _isEqEnabled(eqState);
                return PlayerDockAction(
                  icon: Icons.equalizer_rounded,
                  label: l10n.tr('eq'),
                  isActive: isEqActive,
                  onTap: () =>
                      Navigator.of(context).pushNamed(AppRouter.equalizerRoute),
                );
              },
            ),
          ),
          Expanded(
            child: BlocSelector<PlayerBloc, PlayerState, bool>(
              selector: (state) => state.isSleepTimerActive,
              builder: (context, isActive) {
                return PlayerDockAction(
                  icon: isActive
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                  label: l10n.tr('timer'),
                  isActive: isActive,
                  onTap: () => showSleepTimerSheet(context),
                );
              },
            ),
          ),
          Expanded(
            child: PlayerDockAction(
              icon: Icons.info_outline_rounded,
              label: l10n.tr('info'),
              onTap: () {
                if (songModel != null) showTrackInfoSheet(context, songModel!);
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact clickable preview of the next track in queue.
class PlayerUpNextPill extends StatelessWidget {
  const PlayerUpNextPill({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.currentIndex != curr.currentIndex ||
          prev.playlist.length != curr.playlist.length,
      builder: (context, state) {
        final nextIndex = state.currentIndex + 1;
        if (nextIndex < 0 || nextIndex >= state.playlist.length) {
          return const SizedBox.shrink();
        }
        final nextSong = state.playlist[nextIndex];
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () {
              HapticFeedback.selectionClick();
              showUpNextSheet(context);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.queue_music_rounded,
                    size: 14,
                    color: colorScheme.primary.withValues(alpha: 0.85),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${l10n.tr('next')}: ',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      nextSong.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface.withValues(alpha: 0.78),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
