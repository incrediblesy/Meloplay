import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/services/preferences/app_preferences.dart';

const List<String> defaultHomeSectionOrder = [
  'hero',
  'shortcuts',
  'activity',
  'recentAlbums',
  'pinnedPlaylists',
  'recentlyAdded',
];

String homeSectionLabel(AppLocalizations l10n, String id) {
  return switch (id) {
    'hero' => l10n.tr('continueListening'),
    'shortcuts' => l10n.tr('shuffleAll'),
    'activity' => l10n.tr('listeningActivity'),
    'recentAlbums' => l10n.tr('recentlyPlayedAlbums'),
    'pinnedPlaylists' => l10n.tr('pinnedPlaylists'),
    'recentlyAdded' => l10n.tr('recentlyAdded'),
    _ => id,
  };
}

List<String> resolveVisibleHomeSections(AppPreferences? storage) {
  final rawOrder = storage?.get<List<dynamic>>(PreferenceKey.homeSectionsOrder);
  final rawHidden = storage?.get<List<dynamic>>(
    PreferenceKey.homeHiddenSections,
  );
  final hidden = rawHidden?.map((item) => item.toString()).toSet() ?? {};
  final validSections = defaultHomeSectionOrder.toSet();
  final ordered = <String>[];
  for (final item in rawOrder ?? const <dynamic>[]) {
    final section = item.toString();
    if (validSections.contains(section) && !ordered.contains(section)) {
      ordered.add(section);
    }
  }
  for (final section in defaultHomeSectionOrder) {
    if (!ordered.contains(section)) ordered.add(section);
  }
  final visible = ordered
      .where((section) => !hidden.contains(section))
      .toList();
  return visible.isEmpty ? defaultHomeSectionOrder : visible;
}
