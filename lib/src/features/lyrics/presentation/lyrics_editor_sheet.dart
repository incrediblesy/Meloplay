import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/widgets/sheets/app_sheet_actions.dart';

/// Bottom-sheet form body for editing or attaching `.lrc` lyrics to a song.
class LyricsEditorSheetBody extends StatefulWidget {
  const LyricsEditorSheetBody({super.key, required this.initialText});

  final String initialText;

  @override
  State<LyricsEditorSheetBody> createState() => _LyricsEditorSheetBodyState();
}

class _LyricsEditorSheetBodyState extends State<LyricsEditorSheetBody> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          maxLines: 6,
          minLines: 3,
          decoration: InputDecoration(
            hintText: l10n.tr('lyricsEditorHint'),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.smMd),
        AppSheetActions(
          stacked: false,
          secondaryLabel: l10n.tr('cancel'),
          onSecondary: () => Navigator.of(context).pop(),
          primaryLabel: l10n.tr('saveLyrics'),
          onPrimary: () => Navigator.of(context).pop(_controller.text.trim()),
        ),
      ],
    );
  }
}
