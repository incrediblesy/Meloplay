import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/extensions/int_extensions.dart';
import 'package:meloplay/src/core/extensions/song_model_extensions.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/media/media_library.dart';
import 'package:meloplay/src/core/shared/sheets/app_bottom_sheet.dart';

/// Displays detailed metadata for a local audio track in a consistent bottom sheet.
Future<void> showTrackInfoSheet(BuildContext context, SongModel song) {
  final sizeMb = (song.size / (1024 * 1024)).toStringAsFixed(2);
  final duration = (song.duration ?? 0).toHms();
  final kbps = song.bitrateKbps;
  final formatParts = <String>[
    if (song.fileExtension.isNotEmpty) song.fileExtension.toUpperCase(),
    if (kbps != null) '$kbps kbps',
  ];

  final rows = <(String, String)>[
    ('Title', song.title),
    ('Artist', song.artist ?? 'Unknown'),
    if (song.albumArtist != null &&
        song.albumArtist!.trim().isNotEmpty &&
        song.albumArtist != song.artist)
      ('Album Artist', song.albumArtist!),
    ('Album', song.album ?? 'Unknown'),
    if (song.year != null && song.year! > 0) ('Year', '${song.year}'),
    if (song.genre != null && song.genre!.trim().isNotEmpty)
      ('Genre', song.genre!),
    if (song.discNumber != null && song.discNumber!.trim().isNotEmpty)
      ('Disc', song.discNumber!)
    else if (song.explicitDiscNumber != null)
      ('Disc', '${song.explicitDiscNumber}'),
    ('Duration', duration),
    ('Size', '$sizeMb MB'),
    if (formatParts.isNotEmpty) ('Format', formatParts.join(' • ')),
    if (song.mimeType != null && song.mimeType!.isNotEmpty)
      ('MIME', song.mimeType!),
    ('Path', song.data),
  ];

  return showAppBottomSheet<void>(
    context: context,
    title: AppLocalizations.of(context).tr('trackDetails'),
    subtitle: song.artist ?? 'Unknown Artist',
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
