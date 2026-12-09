import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/l10n/app_localizations.dart';

/// Shared 50dp top header for primary navigation tabs (`Home`, `Library`,
/// `Playlists`, `Search`) matching [AppBarTheme.toolbarHeight].
class PrimaryTabHeader extends StatelessWidget {
  const PrimaryTabHeader({super.key, required this.title, this.onOpenSettings});

  final String title;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return SizedBox(
      height: 50,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, onOpenSettings != null ? 4 : 16, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: colorScheme.onSurface,
                ),
              ),
            ),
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
