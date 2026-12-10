import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/extensions/int_extensions.dart';
import 'package:meloplay/src/shared/media/models/song_model_extensions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/shared/media/library/media_library.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_bottom_sheet.dart';

/// Displays detailed metadata for a local audio track in a consistent bottom sheet.
Future<void> showTrackInfoSheet(BuildContext context, SongModel song) {
  final l10n = AppLocalizations.of(context);
  final sizeMb = (song.size / (1024 * 1024)).toStringAsFixed(2);
  final duration = (song.duration ?? 0).toHms();
  final kbps = song.bitrateKbps;
  final formatParts = <String>[
    if (song.fileExtension.isNotEmpty) song.fileExtension.toUpperCase(),
    if (kbps != null) '$kbps kbps',
  ];

  final rows = <(String, String)>[
    (l10n.tr('titleLabel'), song.title),
    (l10n.tr('artistLabel'), song.artist ?? l10n.tr('unknown')),
    if (song.albumArtist != null &&
        song.albumArtist!.trim().isNotEmpty &&
        song.albumArtist != song.artist)
      (l10n.tr('albumArtistLabel'), song.albumArtist!),
    (l10n.tr('albumLabel'), song.album ?? l10n.tr('unknown')),
    if (song.year != null && song.year! > 0)
      (l10n.tr('yearLabel'), '${song.year}'),
    if (song.genre != null && song.genre!.trim().isNotEmpty)
      (l10n.tr('genreLabel'), song.genre!),
    if (song.discNumber != null && song.discNumber!.trim().isNotEmpty)
      (l10n.tr('discLabel'), song.discNumber!)
    else if (song.explicitDiscNumber != null)
      (l10n.tr('discLabel'), '${song.explicitDiscNumber}'),
    (l10n.tr('durationLabel'), duration),
    (l10n.tr('sizeLabel'), '$sizeMb MB'),
    if (formatParts.isNotEmpty)
      (l10n.tr('formatLabel'), formatParts.join(' • ')),
    if (song.mimeType != null && song.mimeType!.isNotEmpty)
      (l10n.tr('mimeLabel'), song.mimeType!),
    (l10n.tr('pathLabel'), song.data),
  ];

  return showAppBottomSheet<void>(
    context: context,
    title: l10n.tr('trackDetails'),
    subtitle: song.artist ?? l10n.tr('unknownArtist'),
    builder: (sheetContext) {
      final colorScheme = Theme.of(sheetContext).colorScheme;
      return SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: rows.map((row) {
            final (label, value) = row;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  Expanded(
                    child: SelectableText(
                      value,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      );
    },
  );
}
