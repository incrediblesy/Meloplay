import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meloplay/src/core/extensions/int_extensions.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/app/navigation/show_player_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/presentation/player/animated_eq_bars.dart';
import 'package:meloplay/src/shared/presentation/player/current_song_scope.dart';
import 'package:meloplay/src/app/widgets/sheets/song_options_sheet.dart';
import 'package:meloplay/src/shared/media/presentation/cached_artwork.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/app/widgets/layout/song_row_metrics.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class SongListTile extends StatefulWidget {
  final SongModel song;
  final List<SongModel> songs;
  final bool showAlbumArt;
  final int? trackNumber;
  final int? discNumber;
  final String? trailingBadge;
  final bool isSelectionMode;
  final bool isSelected;
  final ValueChanged<bool?>? onSelectionChanged;

  // For queue
  final bool isQueueMode;
  final int? queueIndex;
  final VoidCallback? onTapOverride;
  final VoidCallback? removeFromQueue;
  final VoidCallback? onRemoveFromPlaylist;

  const SongListTile({
    super.key,
    required this.song,
    required this.songs,
    this.showAlbumArt = true,
    this.trackNumber,
    this.discNumber,
    this.trailingBadge,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onSelectionChanged,
    this.isQueueMode = false,
    this.queueIndex,
    this.onTapOverride,
    this.removeFromQueue,
    this.onRemoveFromPlaylist,
  });

  @override
  State<SongListTile> createState() => _SongListTileState();
}

class _SongListTileState extends State<SongListTile> {
  @override
  Widget build(BuildContext context) {
    final metrics = SongRowMetrics.of(context);
    if (widget.isSelectionMode) {
      return _buildSelectionTile(metrics);
    }

    final songId = widget.song.id.toString();
    final scopedIsCurrent = CurrentSongScope.maybeIsCurrent(context, songId);
    if (scopedIsCurrent != null) {
      return _buildNormalTile(scopedIsCurrent, metrics);
    }

    return BlocSelector<PlayerBloc, PlayerState, bool>(
      selector: (state) => state.currentSong?.id == songId,
      builder: (context, isCurrent) {
        return _buildNormalTile(isCurrent, metrics);
      },
    );
  }

  bool get _inlineDuration =>
      !widget.isQueueMode &&
      widget.trackNumber == null &&
      widget.trailingBadge == null;
  Widget _buildNormalTile(bool isCurrent, SongRowMetrics metrics) {
    final tile = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.sm,
        metrics.outerPadding,
        AppSpacing.xs,
        metrics.outerPadding,
      ),
      child: Material(
        color: isCurrent
            ? ThemeColors.activeTrackSurface(context)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () {
            if (widget.onTapOverride != null) {
              widget.onTapOverride!();
              return;
            }
            if (isCurrent) {
              showPlayerSheet(context);
            } else {
              context.read<PlayerBloc>().add(
                PlayerLoadPlaylist(
                  mediaItem: widget.song.toMediaItem(),
                  playlist: widget.songs,
                ),
              );
            }
          },
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.sm,
              metrics.innerPadding,
              0,
              metrics.innerPadding,
            ),
            child: Row(
              children: [
                if (widget.showAlbumArt) ...[
                  _buildLeading(isCurrent, artSize: metrics.artwork),
                  const SizedBox(width: AppSpacing.smMd),
                ] else if (widget.trackNumber != null) ...[
                  _buildTrackNumberLeading(isCurrent),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildTitle(isCurrent, context),
                      const SizedBox(height: SongRowMetrics.textGap),
                      _buildSubtitleLine(),
                    ],
                  ),
                ),
                _buildTrailing(context, isCurrent),
              ],
            ),
          ),
        ),
      ),
    );

    return tile;
  }

  Widget _buildSelectionTile(SongRowMetrics metrics) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.sm,
        metrics.outerPadding,
        AppSpacing.xs,
        metrics.outerPadding,
      ),
      child: Material(
        color: widget.isSelected
            ? colorScheme.primary.withValues(alpha: 0.14)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: () => widget.onSelectionChanged?.call(!widget.isSelected),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              AppSpacing.sm,
              metrics.innerPadding,
              0,
              metrics.innerPadding,
            ),
            child: Row(
              children: [
                if (widget.showAlbumArt) ...[
                  CachedArtwork(
                    id: widget.song.albumId ?? 0,
                    type: ArtworkKind.album,
                    fallbackAudioId: widget.song.id,
                    size: metrics.artwork,
                    decodeSize: 128,
                    borderRadius: AppRadius.artwork,
                  ),
                  const SizedBox(width: AppSpacing.smMd),
                ],
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: SongRowMetrics.titleSize,
                          height: SongRowMetrics.lineHeight,
                          fontWeight: widget.isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: widget.isSelected
                              ? colorScheme.primary
                              : colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: SongRowMetrics.textGap),
                      _buildSubtitleLine(),
                    ],
                  ),
                ),
                SizedBox.square(
                  dimension: 48,
                  child: Checkbox(
                    value: widget.isSelected,
                    onChanged: widget.onSelectionChanged,
                    activeColor: colorScheme.primary,
                    checkColor: colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.xsLg),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTrackNumberLeading(bool isCurrent) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasDisc = widget.discNumber != null;
    return SizedBox(
      width: hasDisc ? 36 : 32,
      height: AppSizing.size44,
      child: Center(
        child: isCurrent
            ? BlocSelector<PlayerBloc, PlayerState, bool>(
                selector: (state) => state.isPlaying,
                builder: (context, isPlaying) => AnimatedEqBars(
                  isPlaying: isPlaying,
                  color: colorScheme.primary,
                  size: AppSizing.size16,
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasDisc)
                    Text(
                      'D${widget.discNumber}',
                      style: TextStyle(
                        fontSize: AppSizing.font10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.2,
                        color: colorScheme.primary.withValues(alpha: 0.78),
                      ),
                    ),
                  Text(
                    '${widget.trackNumber}',
                    style: TextStyle(
                      fontSize: hasDisc ? 13 : 14,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: colorScheme.onSurface.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLeading(bool isCurrent, {required double artSize}) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: artSize,
      height: artSize,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CachedArtwork(
            id: widget.song.albumId ?? 0,
            type: ArtworkKind.album,
            fallbackAudioId: widget.song.id,
            size: artSize,
            decodeSize: 128,
            borderRadius: AppRadius.artwork,
          ),
          if (isCurrent)
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.artwork),
                color: AppArtworkColors.scrim(0.52),
              ),
              child: Center(
                child: BlocSelector<PlayerBloc, PlayerState, bool>(
                  selector: (state) => state.isPlaying,
                  builder: (context, isPlaying) {
                    return AnimatedEqBars(
                      isPlaying: isPlaying,
                      color: colorScheme.primary,
                      size: AppSizing.size19,
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTitle(bool isCurrent, BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Text(
      widget.song.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
        color: isCurrent ? colorScheme.primary : colorScheme.onSurface,
        fontSize: SongRowMetrics.titleSize,
        height: SongRowMetrics.lineHeight,
        letterSpacing: -0.1,
      ),
    );
  }

  Widget _buildSubtitleLine() {
    final l10n = AppLocalizations.of(context);
    final artist = l10n.mediaLabel(
      widget.song.artist,
      fallback: l10n.tr('unknown'),
    );
    final text = Text(
      artist,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: SongRowMetrics.subtitleSize,
        height: SongRowMetrics.lineHeight,
        color: ThemeColors.onSurfaceMuted(context),
      ),
    );
    if (!_inlineDuration || (widget.song.duration ?? 0) <= 0) return text;
    return LayoutBuilder(
      builder: (context, constraints) {
        return Row(
          children: [
            Expanded(child: text),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * 0.72,
              ),
              child: _buildDurationLabel(context),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDurationLabel(BuildContext context) {
    final duration = widget.song.duration ?? 0;
    if (duration <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSpacing.xsSm),
      child: Text(
        duration.toHms(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: AppSizing.font12,
          height: SongRowMetrics.lineHeight,
          fontWeight: FontWeight.w500,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: Theme.of(context).colorScheme.onSurface
              .withValues(alpha: 0.62),
        ),
      ),
    );
  }

  Widget _buildTrailing(BuildContext context, bool isPlaying) {
    final l10n = AppLocalizations.of(context);
    // If in queue mode, show reorder and remove button
    if (widget.isQueueMode) {
      final dragHandle = Semantics(
        label: l10n.tr('reorder'),
        button: true,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            child: Icon(
              Icons.drag_handle_rounded,
              color: Theme.of(context).colorScheme.onSurface
                  .withValues(alpha: 0.55),
            ),
          ),
        ),
      );
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded, size: AppSizing.size20),
            tooltip: l10n.tr('remove'),
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.7),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: widget.removeFromQueue,
          ),
          if (widget.queueIndex != null)
            ReorderableDragStartListener(
              index: widget.queueIndex!,
              child: dragHandle,
            )
          else
            dragHandle,
        ],
      );
    }

    // Original popup menu for normal mode
    if (widget.isSelectionMode) {
      return Checkbox(
        value: widget.isSelected,
        onChanged: widget.onSelectionChanged,
        activeColor: Theme.of(context).colorScheme.primary,
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.trailingBadge != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xsLg,
              vertical: AppSpacing.xxs,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadius.artwork),
            ),
            child: Text(
              widget.trailingBadge!,
              style: TextStyle(
                fontSize: AppSizing.font11,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xsSm),
        ],
        if (!_inlineDuration) _buildDurationLabel(context),
        IconButton(
          icon: Icon(
            Icons.more_vert_rounded,
            size: AppSizing.size20,
            color: Theme.of(context).colorScheme.onSurface
                .withValues(alpha: 0.65),
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          tooltip: l10n.tr('options'),
          onPressed: () {
            HapticFeedback.selectionClick();
            showSongOptionsSheet(
              context,
              song: widget.song,
              onRemoveFromPlaylist: widget.onRemoveFromPlaylist,
            );
          },
        ),
      ],
    );
  }
}
