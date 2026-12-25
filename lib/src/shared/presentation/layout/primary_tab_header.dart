import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Shared 50dp top header for primary navigation tabs (`Home`, `Library`,
/// `Playlists`, `Search`) matching [AppBarTheme.toolbarHeight].
class PrimaryTabHeader extends StatelessWidget {
  const PrimaryTabHeader({
    super.key,
    required this.title,
    this.onOpenSettings,
    this.trailingAction,
    this.titleSize = 22,
  });

  final String title;
  final VoidCallback? onOpenSettings;
  final Widget? trailingAction;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final hasTrailing = trailingAction != null || onOpenSettings != null;
    final titleFontSize = MediaQuery.textScalerOf(context).scale(titleSize);
    final headerHeight = math.max(50.0, titleFontSize + 16);

    return SizedBox(
      height: headerHeight,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          hasTrailing ? AppSpacing.xs : AppSpacing.md,
          0,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: titleSize,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
            ?trailingAction,
            if (onOpenSettings != null)
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                tooltip: l10n.tr('settings'),
                onPressed: onOpenSettings,
              ),
          ],
        ),
      ),
    );
  }
}
