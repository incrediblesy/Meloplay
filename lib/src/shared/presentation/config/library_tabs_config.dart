import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';

/// Canonical Library sub-tab IDs in default order.
const List<String> defaultLibraryTabOrder = [
  'songs',
  'albums',
  'artists',
  'genres',
  'folders',
];

String libraryTabLabel(AppLocalizations l10n, String id) {
  return switch (id) {
    'songs' => l10n.tr('songs'),
    'albums' => l10n.tr('albums'),
    'artists' => l10n.tr('artists'),
    'genres' => l10n.tr('genres'),
    'folders' => l10n.tr('folders'),
    _ => id,
  };
}

/// Resolves the ordered list of currently visible Library tab IDs from storage,
/// always guaranteeing at least one visible tab.
List<String> resolveVisibleLibraryTabs(AppPreferences? storage) {
  if (storage == null) return defaultLibraryTabOrder;
  final rawOrder = storage.get<List<dynamic>>(PreferenceKey.libraryTabsOrder);
  final rawHidden = storage.get<List<dynamic>>(PreferenceKey.libraryHiddenTabs);
  final hidden = rawHidden != null
      ? rawHidden.map((e) => e.toString()).toSet()
      : <String>{};

  final valid = defaultLibraryTabOrder.toSet();
  final ordered = <String>[];
  if (rawOrder != null) {
    for (final item in rawOrder) {
      final id = item.toString();
      if (valid.contains(id) && !ordered.contains(id)) {
        ordered.add(id);
      }
    }
  }
  for (final fallback in defaultLibraryTabOrder) {
    if (!ordered.contains(fallback)) ordered.add(fallback);
  }
  final visible = ordered.where((id) => !hidden.contains(id)).toList();
  return visible.isNotEmpty ? visible : defaultLibraryTabOrder;
}
