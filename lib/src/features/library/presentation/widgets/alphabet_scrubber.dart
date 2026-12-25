import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/app_motion.dart';

/// Vertical quick-jump scrubber bar overlaid on the songs list.
class AlphabetScrubber extends StatelessWidget {
  const AlphabetScrubber({
    super.key,
    required this.onLetterChanged,
    this.activeLetter,
    this.letters = defaultLetters,
  });

  final ValueChanged<String?> onLetterChanged;
  final String? activeLetter;
  final List<String> letters;

  static const List<String> defaultLetters = [
    '#',
    'A',
    'B',
    'C',
    'D',
    'E',
    'F',
    'G',
    'H',
    'I',
    'J',
    'K',
    'L',
    'M',
    'N',
    'O',
    'P',
    'Q',
    'R',
    'S',
    'T',
    'U',
    'V',
    'W',
    'X',
    'Y',
    'Z',
  ];

  static const Map<String, String> _diacriticFold = {
    'À': 'A',
    'Á': 'A',
    'Â': 'A',
    'Ã': 'A',
    'Ä': 'A',
    'Å': 'A',
    'Ç': 'C',
    'È': 'E',
    'É': 'E',
    'Ê': 'E',
    'Ë': 'E',
    'Ì': 'I',
    'Í': 'I',
    'Î': 'I',
    'Ï': 'I',
    'Ñ': 'N',
    'Ò': 'O',
    'Ó': 'O',
    'Ô': 'O',
    'Õ': 'O',
    'Ö': 'O',
    'Ø': 'O',
    'Ù': 'U',
    'Ú': 'U',
    'Û': 'U',
    'Ü': 'U',
    'Ý': 'Y',
    'Ё': 'Е',
  };

  /// Extracts a normalized leading index character for Latin (folding common
  /// accents), Cyrillic, and other Unicode letter scripts; digits and symbols
  /// map to `#`.
  static String indexKeyFor(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return '#';
    final firstRune = trimmed.runes.first;
    final raw = String.fromCharCode(firstRune).toUpperCase();
    final folded = _diacriticFold[raw] ?? raw;
    if (RegExp(r'\p{L}', unicode: true).hasMatch(folded)) {
      return folded;
    }
    return '#';
  }

  /// Builds an ordered list of unique index keys from [titles].
  static List<String> buildLettersForTitles(Iterable<String> titles) {
    final seen = <String>{};
    final result = <String>[];
    for (final title in titles) {
      final key = indexKeyFor(title);
      if (seen.add(key)) {
        result.add(key);
      }
    }
    return result.isEmpty ? defaultLetters : result;
  }

  void _handlePosition(double localY, double height) {
    if (height <= 0 || letters.isEmpty) return;
    final idx = ((localY / height) * letters.length).floor().clamp(
      0,
      letters.length - 1,
    );
    onLetterChanged(letters[idx]);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: AppLocalizations.of(context).tr('alphabetJump'),
      value: activeLetter,
      customSemanticsActions: {
        for (final letter in letters)
          CustomSemanticsAction(label: letter): () {
            onLetterChanged(letter);
            onLetterChanged(null);
          },
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (d) =>
                _handlePosition(d.localPosition.dy, constraints.maxHeight),
            onVerticalDragUpdate: (d) =>
                _handlePosition(d.localPosition.dy, constraints.maxHeight),
            onVerticalDragEnd: (_) => onLetterChanged(null),
            onVerticalDragCancel: () => onLetterChanged(null),
            onTapDown: (d) =>
                _handlePosition(d.localPosition.dy, constraints.maxHeight),
            onTapUp: (_) => onLetterChanged(null),
            onTapCancel: () => onLetterChanged(null),
            child: SizedBox(
              width: AppSizing.size48,
              child: Center(
                child: Container(
                  width: AppSizing.size24,
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.xsSm,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.28,
                    ),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: letters.map((letter) {
                      final isActive = letter == activeLetter;
                      return Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: AnimatedScale(
                            scale: isActive ? 1.45 : 1.0,
                            duration: disableAnimations
                                ? Duration.zero
                                : AppMotion.fast,
                            child: Text(
                              letter,
                              style: TextStyle(
                                fontSize: AppSizing.font10,
                                fontWeight: isActive
                                    ? FontWeight.w900
                                    : FontWeight.w700,
                                color: isActive
                                    ? colorScheme.primary
                                    : colorScheme.onSurface.withValues(
                                        alpha: 0.65,
                                      ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
