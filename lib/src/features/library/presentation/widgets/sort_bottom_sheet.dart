import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sort_sheet.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';
import 'package:meloplay/src/features/library/bloc/library/library_bloc.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/shared/presentation/di/app_scope.dart';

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

/// Opens the shared sort sheet for songs.
Future<void> showSortSongsSheet(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final preferences = AppScope.require<AppPreferences>(context);
  final currentSort = preferences.getOrDefault<int>(
    PreferenceKey.songSortType,
    SongSortField.title.index,
  );
  final currentOrder = preferences.getOrDefault<int>(
    PreferenceKey.songOrderType,
    SortOrder.ascending.index,
  );
  final result = await showAppSortSheet<int>(
    context: context,
    title: l10n.tr('sortSongs'),
    current: currentSort,
    currentOrder: currentOrder,
    showOrder: true,
    options: [
      for (final field in SongSortField.values)
        AppSortOption<int>(
          value: field.index,
          label: songSortFieldLabel(field, l10n),
          icon: songSortFieldIcon(field),
        ),
    ],
  );
  if (result == null || !context.mounted) return;
  context.read<LibraryBloc>().add(SortSongsEvent(result.value, result.order));
}
