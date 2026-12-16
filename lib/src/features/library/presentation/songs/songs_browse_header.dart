import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/app/di/service_locator.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/storage/app_storage.dart';
import 'package:meloplay/src/core/storage/hive_box.dart';
import 'package:meloplay/src/shared/media/presentation/collections/library_section_bar.dart';
import 'package:meloplay/src/features/library/presentation/widgets/sort_bottom_sheet.dart';
import 'package:meloplay/src/features/playback/bloc/player/player_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';

class SongsBrowseHeader extends StatelessWidget {
  const SongsBrowseHeader({
    required this.songs,
    required this.sortType,
    required this.totalDuration,
    super.key,
  });

  final List<SongModel> songs;
  final int sortType;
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
    final isDescending =
        sl.isRegistered<AppStorage>() &&
        sl<AppStorage>().getValue<int>(
              HiveBox.songOrderTypeKey,
              defaultValue: SortOrder.ascending.index,
            ) ==
            SortOrder.descending.index;

    return Row(
      children: [
        Expanded(
          child: Text(
            '${songs.length} ${songs.length == 1 ? l10n.tr('songSingular') : l10n.tr('songPlural')} • ${_statsText(l10n)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface.withValues(alpha: 0.72),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SortPillButton(
          label: sortLabel,
          icon: isDescending
              ? Icons.arrow_downward_rounded
              : Icons.arrow_upward_rounded,
          maxLabelWidth: 76,
          onTap: () => showSortSongsSheet(context),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: l10n.tr('playAll'),
          child: Material(
            color: colorScheme.primary.withValues(alpha: 0.14),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: songs.isEmpty
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      context.read<PlayerBloc>().add(
                        const PlayerSetShuffle(false),
                      );
                      context.read<PlayerBloc>().add(
                        PlayerLoadPlaylist(
                          mediaItem: songs.first.toMediaItem(),
                          playlist: songs,
                        ),
                      );
                    },
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 20,
                  color: colorScheme.primary,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: l10n.tr('shuffle'),
          child: Material(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.48),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: songs.isEmpty
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      final idx =
                          DateTime.now().millisecondsSinceEpoch % songs.length;
                      context.read<PlayerBloc>().add(
                        const PlayerSetShuffle(true),
                      );
                      context.read<PlayerBloc>().add(
                        PlayerLoadPlaylist(
                          mediaItem: songs[idx].toMediaItem(),
                          playlist: songs,
                        ),
                      );
                    },
              child: SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  Icons.shuffle_rounded,
                  size: 17,
                  color: colorScheme.onSurface.withValues(alpha: 0.82),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
