import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/features/library/presentation/widgets/sort_bottom_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

class SongsBrowseHeader extends StatelessWidget {
  const SongsBrowseHeader({
    required this.songs,
    required this.sortType,
    this.sortOrder = 0,
    required this.totalDuration,
    super.key,
  });

  final List<SongModel> songs;
  final int sortType;
  final int sortOrder;
  final Duration totalDuration;

  String _statsText(AppLocalizations l10n) {
    final h = totalDuration.inHours;
    final m = totalDuration.inMinutes.remainder(60);
    return h > 0
        ? '$h ${l10n.tr('hrShort')} $m ${l10n.tr('minShort')}'
        : '$m ${l10n.tr('minShort')}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final field = sortType >= 0 && sortType < SongSortField.values.length
        ? SongSortField.values[sortType]
        : SongSortField.title;
    final sortLabel = songSortFieldLabel(field, l10n);
    final descending = sortOrder == SortOrder.descending.index;
    final summary = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${songs.length} ${l10n.tr(songs.length == 1 ? 'songSingular' : 'songPlural')}',
          style: const TextStyle(
            fontSize: AppSizing.font14,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          _statsText(l10n),
          style: TextStyle(
            fontSize: AppSizing.font12,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final stack = constraints.maxWidth < 276 * scale;
        final labelWidth = stack
            ? (constraints.maxWidth - 135).clamp(0.0, 132.0)
            : 88.0;
        final labelMeasure = TextPainter(
          text: TextSpan(
            text: sortLabel,
            style: const TextStyle(
              fontSize: AppSizing.font12,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout(maxWidth: labelWidth);
        final showSortLabel = !labelMeasure.didExceedMaxLines;
        labelMeasure.dispose();
        final actions = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SortPillButton(
              label: showSortLabel ? sortLabel : null,
              icon: descending
                  ? Icons.arrow_downward_rounded
                  : Icons.arrow_upward_rounded,
              tooltip:
                  '$sortLabel · ${l10n.tr(descending ? 'descending' : 'ascending')}',
              maxLabelWidth: labelWidth,
              onTap: () => showSortSongsSheet(context),
            ),
            _playAction(context, shuffle: false),
            _playAction(context, shuffle: true),
          ],
        );
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              summary,
              Align(alignment: AlignmentDirectional.centerEnd, child: actions),
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: summary),
            const SizedBox(width: AppSpacing.sm),
            actions,
          ],
        );
      },
    );
  }

  Widget _playAction(BuildContext context, {required bool shuffle}) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: AppLocalizations.of(context).tr(shuffle ? 'shuffle' : 'playAll'),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: songs.isEmpty
            ? null
            : () {
                HapticFeedback.selectionClick();
                final index = shuffle
                    ? DateTime.now().millisecondsSinceEpoch % songs.length
                    : 0;
                context.read<PlayerBloc>()
                  ..add(PlayerSetShuffle(shuffle))
                  ..add(
                    PlayerLoadPlaylist(
                      mediaItem: songs[index].toMediaItem(),
                      playlist: songs,
                    ),
                  );
              },
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: CircleAvatar(
              radius: AppSizing.avatarRadiusXl,
              backgroundColor: songs.isEmpty || shuffle
                  ? colors.surfaceContainerHigh
                  : colors.primary,
              foregroundColor: songs.isEmpty
                  ? colors.onSurface.withValues(alpha: 0.38)
                  : shuffle
                  ? colors.onSurfaceVariant
                  : colors.onPrimary,
              child: Icon(
                shuffle ? Icons.shuffle_rounded : Icons.play_arrow_rounded,
                size: AppSizing.size20,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
