import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';

/// Grouped tonal container with a section title for Settings rows.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: colorScheme.primary,
            ),
          ),
        ),
        Material(
          color: ThemeColors.surfaceSubtle(context),
          borderRadius: BorderRadius.circular(AppRadius.card),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                children[i],
                if (i < children.length - 1)
                  Divider(
                    height: 1,
                    indent: 64,
                    endIndent: 14,
                    color: ThemeColors.dividerSubtle(context),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Single interactive row inside a [SettingsGroup].
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.searchKeywords = const [],
    this.onTap,
    this.showChevron = true,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final List<String> searchKeywords;
  final VoidCallback? onTap;
  final bool showChevron;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasSubtitle = subtitle != null && subtitle!.isNotEmpty;

    Widget? resolvedTrailing = trailing;
    if (resolvedTrailing == null && (value != null || showChevron)) {
      resolvedTrailing = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (value != null)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: math.min(
                  140,
                  MediaQuery.sizeOf(context).width * 0.34,
                ),
              ),
              child: Text(
                value!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ThemeColors.onSurfaceMuted(context),
                ),
              ),
            ),
          if (value != null && showChevron) const SizedBox(width: 4),
          if (showChevron)
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colorScheme.onSurface.withValues(alpha: 0.54),
            ),
        ],
      );
    }

    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      minVerticalPadding: 8,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: colorScheme.primary.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 19, color: colorScheme.primary),
      ),
      title: Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: colorScheme.onSurface,
        ),
      ),
      subtitle: hasSubtitle
          ? Text(
              subtitle!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: ThemeColors.onSurfaceMuted(context),
              ),
            )
          : null,
      trailing: resolvedTrailing,
    );
  }
}
