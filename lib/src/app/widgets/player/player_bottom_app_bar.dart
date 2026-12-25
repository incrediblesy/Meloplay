import 'dart:async';
import 'dart:math' as math;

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
import 'package:meloplay/src/app/widgets/player/buttons/next_button.dart';
import 'package:meloplay/src/app/widgets/player/buttons/play_pause_button.dart';
import 'package:meloplay/src/app/widgets/player/buttons/previous_button.dart';
import 'package:meloplay/src/app/widgets/player/seek_bar.dart';
import 'package:meloplay/src/shared/presentation/utils/optional_provider.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

class PlayerBottomAppBar extends StatelessWidget {
  const PlayerBottomAppBar({super.key});

  static double _trackBandHeight(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context);
    final textHeight =
        (scale.scale(14) * 1.2).ceil() + (scale.scale(12) * 1.2).ceil();
    return math.max(48.0, textHeight + 4);
  }

  static double _contentHeight(BuildContext context) =>
      AppSizing.miniPlayerContentExtent + _trackBandHeight(context) - 48;

  /// Vertical space reserved by the docked or floating mini-player, including
  /// the system bottom inset. List surfaces use this so the final row is never
  /// hidden behind the player.
  static double reservedExtent(BuildContext context) {
    final floating =
        maybeRead<ThemeBloc>(context)?.state.floatingMiniPlayer ?? false;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hasTrack = context.select<PlayerBloc?, bool>(
      (bloc) => bloc?.state.currentSong != null,
    );
    if (!hasTrack) return bottomInset;
    return _contentHeight(context) +
        bottomInset +
        (floating ? AppSpacing.sm : 0);
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: BlocBuilder<PlayerBloc, PlayerState>(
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
    ),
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
            ? const EdgeInsets.fromLTRB(
                AppSpacing.smMd,
                0,
                AppSpacing.smMd,
                AppSpacing.sm,
              )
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
              const detailsChrome =
                  AppSizing.miniPlayerArtwork + 2 * AppSpacing.sm;
              final queueFits =
                  constraints.maxWidth - 4 * 48 - detailsChrome >= 96;
              final colors = Theme.of(context).colorScheme;
              return SizedBox(
                height: PlayerBottomAppBar._contentHeight(context),
                child: Column(
                  children: [
                    SizedBox(
                      height: PlayerBottomAppBar._trackBandHeight(context),
                      child: Row(
                        children: [
                          Expanded(child: _MiniTrackDetails(item: item)),
                          const PreviousButton(iconSize: AppSizing.iconLg),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox.square(
                                dimension: 42,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.primary,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                              PlayPauseButton(
                                width: AppSizing.iconLg,
                                color: colors.onPrimary,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: AppSizing.size48,
                                  height: AppSizing.size48,
                                ),
                              ),
                            ],
                          ),
                          const NextButton(iconSize: AppSizing.iconLg),
                          if (preference.queue && !isQueueRoute && queueFits)
                            IconButton(
                              constraints: const BoxConstraints.tightFor(
                                width: AppSizing.size48,
                                height: AppSizing.size48,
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
    final l10n = AppLocalizations.of(context);
    final subtitle = l10n.mediaLabel(
      item.artist,
      fallback: l10n.tr('unknownArtist'),
    );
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
                duration: AppMotion.resolve(
                  context,
                  const Duration(milliseconds: 100),
                ),
                child: CachedArtwork(
                  key: ValueKey(id),
                  id: id,
                  type: ArtworkKind.audio,
                  size: AppSizing.miniPlayerArtwork,
                  borderRadius: AppRadius.artwork,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      MarqueeText(
                        item.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: AppSizing.font14,
                          height: AppSizing.lineHeightTight,
                        ),
                      ),
                      Semantics(
                        label: subtitle,
                        excludeSemantics: true,
                        child: MarqueeText(
                          constraints.maxWidth >= 112 ? subtitle : subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: AppSizing.font12,
                            height: AppSizing.lineHeightTight,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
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
