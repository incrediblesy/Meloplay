import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';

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
            hintText: '[00:12.34] First line...\nor /path/to/song.lrc',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.tr('cancel')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(
                onPressed: () =>
                    Navigator.of(context).pop(_controller.text.trim()),
                child: Text(l10n.tr('saveLyrics')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
