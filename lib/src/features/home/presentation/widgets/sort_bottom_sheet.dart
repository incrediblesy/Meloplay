import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/di/service_locator.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/storage/app_storage.dart';
import 'package:meloplay/src/core/services/storage/hive_box.dart';
import 'package:meloplay/src/core/shared/sheets/app_bottom_sheet.dart';
import 'package:meloplay/src/core/shared/layout/app_segmented_button.dart';
import 'package:meloplay/src/features/home/bloc/home/home_bloc.dart';
import 'package:meloplay/src/core/media/media_library.dart';

/// Returns the localized display label for a [SongSortField].
String songSortFieldLabel(SongSortField field, AppLocalizations l10n) =>
    switch (field) {
      SongSortField.title => l10n.tr('sortFieldTitle'),
      SongSortField.artist => l10n.tr('sortFieldArtist'),
      SongSortField.album => l10n.tr('sortFieldAlbum'),
      SongSortField.duration => l10n.tr('sortFieldDuration'),
      SongSortField.dateAdded => l10n.tr('sortFieldDateAdded'),
      SongSortField.size => l10n.tr('sortFieldSize'),
      SongSortField.displayName => l10n.tr('sortFieldFileName'),
    };

/// Returns the icon associated with a [SongSortField].
IconData songSortFieldIcon(SongSortField field) => switch (field) {
  SongSortField.title => Icons.title_rounded,
  SongSortField.artist => Icons.person_outline_rounded,
  SongSortField.album => Icons.album_outlined,
  SongSortField.duration => Icons.schedule_rounded,
  SongSortField.dateAdded => Icons.calendar_today_rounded,
  SongSortField.size => Icons.data_usage_rounded,
  SongSortField.displayName => Icons.description_outlined,
};

/// Opens the Sort Songs sheet using the shared [showAppBottomSheet] chrome.
Future<void> showSortSongsSheet(BuildContext context) {
  return showAppBottomSheet<void>(
    context: context,
    title: AppLocalizations.of(context).tr('sortSongs'),
    builder: (_) => const SortBottomSheet(),
  );
}

class SortBottomSheet extends StatefulWidget {
  const SortBottomSheet({super.key, this.storage});

  final AppStorage? storage;

  @override
  State<SortBottomSheet> createState() => _SortBottomSheetState();
}

class _SortBottomSheetState extends State<SortBottomSheet> {
  late int _currentSortType;
  late int _currentOrderType;

  @override
  void initState() {
    super.initState();
    final storage = widget.storage ?? sl<AppStorage>();
    _currentSortType = storage.getValue<int>(
      HiveBox.songSortTypeKey,
      defaultValue: SongSortField.title.index,
    );
    _currentOrderType = storage.getValue<int>(
      HiveBox.songOrderTypeKey,
      defaultValue: SortOrder.ascending.index,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.tr('sortBy'),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SongSortField.values.map((sortType) {
            final selected = _currentSortType == sortType.index;
            final label = songSortFieldLabel(sortType, l10n);
            return ChoiceChip(
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              avatar: Icon(
                songSortFieldIcon(sortType),
                size: 15,
                color: selected
                    ? colorScheme.onPrimary
                    : colorScheme.onSurface.withValues(alpha: 0.72),
              ),
              label: Text(label),
              selected: selected,
              showCheckmark: false,
              selectedColor: colorScheme.primary,
              backgroundColor: colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.48,
              ),
              side: BorderSide.none,
              labelStyle: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? colorScheme.onPrimary : colorScheme.onSurface,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onSelected: (_) {
                HapticFeedback.selectionClick();
                setState(() => _currentSortType = sortType.index);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.tr('order'),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: 8),
          SegmentedButton<int>(
            showSelectedIcon: false,
            style: appSegmentedButtonStyle(context),
            segments: [
              ButtonSegment<int>(
                value: 0,
                label: Text(l10n.tr('ascending')),
                icon: const Icon(Icons.arrow_upward_rounded, size: 18),
              ),
              ButtonSegment<int>(
                value: 1,
                label: Text(l10n.tr('descending')),
                icon: const Icon(Icons.arrow_downward_rounded, size: 18),
              ),
            ],
            selected: {_currentOrderType},
            onSelectionChanged: (selection) {
              setState(() => _currentOrderType = selection.first);
            },
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.tr('cancel')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: () {
                    context.read<HomeBloc>().add(
                      SortSongsEvent(_currentSortType, _currentOrderType),
                    );
                    Navigator.of(context).pop();
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(l10n.tr('apply')),
                ),
              ),
            ],
          ),
        ],
    );
  }
}
