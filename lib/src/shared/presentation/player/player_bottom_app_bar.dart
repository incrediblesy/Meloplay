import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/navigation/app_router.dart';
import 'package:meloplay/src/app/navigation/show_player_sheet.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/widgets/marquee_text.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/features/appearance/bloc/theme/theme_bloc.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/next_button.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/play_pause_button.dart';
import 'package:meloplay/src/shared/presentation/player/buttons/previous_button.dart';
import 'package:meloplay/src/shared/presentation/player/seek_bar.dart';

class PlayerBottomAppBar extends StatelessWidget {
  const PlayerBottomAppBar({super.key});

  /// Vertical space reserved by the docked or floating mini-player, including
  /// the system bottom inset. List surfaces use this so the final row is never
  /// hidden behind the player.
  static double reservedExtent(BuildContext context) {
    var floating = false;
    try {
      floating = context.select<ThemeBloc, bool>(
        (bloc) => bloc.state.floatingMiniPlayer,
      );
    } catch (_) {}
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return AppSizing.miniPlayerContentExtent +
        bottomInset +
        (floating ? AppSpacing.sm : 0);
  }

  @override
  Widget build(BuildContext context) => BlocBuilder<PlayerBloc, PlayerState>(
    buildWhen: (previous, current) {
      final old = previous.currentSong;
      final item = current.currentSong;
      return old != item ||
          old?.title != item?.title ||
          old?.artist != item?.artist ||
          old?.album != item?.album;
    },
    builder: (context, state) {
      final item = state.currentSong;
      return item == null ? const SizedBox.shrink() : _MiniPlayer(item: item);
    },
  );
}

class _MiniPlayer extends StatelessWidget {
  const _MiniPlayer({required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final preference = context
        .select<ThemeBloc?, ({bool floating, bool queue})>(
          (bloc) => (
            floating: bloc?.state.floatingMiniPlayer ?? false,
            queue: bloc?.state.showMiniPlayerQueue ?? true,
          ),
        );
    final isQueueRoute =
        ModalRoute.settingsOf(context)?.name == AppRouter.queueRoute;
    return SafeArea(
      top: false,
      child: Padding(
        key: const ValueKey('active_mini_player'),
        padding: preference.floating
            ? const EdgeInsets.fromLTRB(12, 0, 12, 8)
            : const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Material(
          key: const ValueKey('mini_player_surface'),
          color: ThemeColors.miniPlayerSurface(context),
          elevation: preference.floating && !ThemeColors.isAmoled(context)
              ? 2
              : 0,
          borderRadius: BorderRadius.circular(
            preference.floating ? 26 : AppRadius.card,
          ),
          clipBehavior: Clip.hardEdge,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SizedBox(
                height: AppSizing.miniPlayerContentExtent,
                child: Column(
                  children: [
                    SizedBox(
                      height: 48,
                      child: Row(
                        children: [
                          Expanded(child: _MiniTrackDetails(item: item)),
                          const PreviousButton(iconSize: AppSizing.iconLg),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary
                                  .withValues(alpha: 0.16),
                              shape: BoxShape.circle,
                            ),
                            child: const PlayPauseButton(
                              width: AppSizing.iconLg,
                              padding: EdgeInsets.zero,
                              constraints: BoxConstraints.tightFor(
                                width: 48,
                                height: 48,
                              ),
                            ),
                          ),
                          const NextButton(iconSize: AppSizing.iconLg),
                          if (preference.queue &&
                              !isQueueRoute &&
                              constraints.maxWidth >= 332)
                            IconButton(
                              constraints: const BoxConstraints.tightFor(
                                width: 48,
                                height: 48,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(
                                Icons.queue_music_rounded,
                                size: AppSizing.iconLg,
                              ),
                              tooltip: AppLocalizations.of(context)
                                  .tr('playQueue'),
                              onPressed: () =>
                                  Navigator.of(context)
                                      .pushNamed(AppRouter.queueRoute),
                            ),
                        ],
                      ),
                    ),
                    const Expanded(child: SeekBar(compact: true)),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _MiniTrackDetails extends StatefulWidget {
  const _MiniTrackDetails({required this.item});

  final MediaItem item;

  @override
  State<_MiniTrackDetails> createState() => _MiniTrackDetailsState();
}

class _MiniTrackDetailsState extends State<_MiniTrackDetails> {
  double _drag = 0;

  void _open() => unawaited(showPlayerSheet(context));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final id = int.tryParse(item.id) ?? 0;
    final subtitle = [
      item.artist ?? AppLocalizations.of(context).tr('unknownArtist'),
      if (item.album case final album? when album.isNotEmpty) album,
    ].join(' · ');
    return GestureDetector(
      onVerticalDragStart: (_) => _drag = 0,
      onVerticalDragUpdate: (details) => _drag += details.primaryDelta ?? 0,
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -240 || _drag < -40) _open();
      },
      onHorizontalDragStart: (_) => _drag = 0,
      onHorizontalDragUpdate: (details) => _drag += details.primaryDelta ?? 0,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        final bloc = context.read<PlayerBloc>();
        if (velocity < -240 || _drag < -40) {
          bloc.add(PlayerNext());
        } else if (velocity > 240 || _drag > 40) {
          bloc.add(const PlayerPrevious(forceSkip: true));
        }
      },
      child: InkWell(
        onTap: _open,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
          child: Row(
            children: [
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 100),
                child: CachedArtwork(
                  key: ValueKey(id),
                  id: id,
                  type: ArtworkKind.audio,
                  size: AppSizing.miniPlayerArtwork,
                  borderRadius: 10,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MarqueeText(
                        item.title,
                        style: theme.textTheme.titleSmall,
                      ),
                      MarqueeText(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
