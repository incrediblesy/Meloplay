import 'package:material_ui/material_ui.dart';

/// Vertical A–Z quick-jump scrubber bar overlaid on the songs list.
class AlphabetScrubber extends StatelessWidget {
  const AlphabetScrubber({
    super.key,
    required this.onLetterChanged,
    this.activeLetter,
  });

  final ValueChanged<String?> onLetterChanged;
  final String? activeLetter;

  static const List<String> _letters = [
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

  void _handlePosition(double localY, double height) {
    if (height <= 0) return;
    final idx = ((localY / height) * _letters.length).floor().clamp(
      0,
      _letters.length - 1,
    );
    onLetterChanged(_letters[idx]);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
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
          child: Container(
            width: 22,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: _letters
                  .map(
                    (letter) {
                      final isActive = letter == activeLetter;
                      return Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: AnimatedScale(
                            scale: isActive ? 1.45 : 1.0,
                            duration: const Duration(milliseconds: 100),
                            child: Text(
                              letter,
                              style: TextStyle(
                                fontSize: 9.5,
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
                    },
                  )
                  .toList(),
            ),
          ),
        );
      },
    );
  }
}
