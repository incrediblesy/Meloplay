import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';
import 'package:meloplay/src/core/design_system/theme/theme_colors.dart';
import 'package:meloplay/src/core/design_system/widgets/app_list_tile.dart';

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
          padding: const EdgeInsets.only(
            left: AppSpacing.xsSm,
            bottom: AppSpacing.sm,
          ),
          child: Text(
            title,
            style: TextStyle(
              fontSize: AppSizing.font16,
              fontWeight: FontWeight.w600,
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
                    height: AppSizing.strokeThin,
                    indent: AppSizing.size64,
                    endIndent: AppSpacing.mdSm,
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
                maxWidth: MediaQuery.sizeOf(context).width * 0.28,
              ),
              child: Text(
                value!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppSizing.font12,
                  fontWeight: FontWeight.w600,
                  color: ThemeColors.onSurfaceMuted(context),
                ),
              ),
            ),
          if (value != null && showChevron)
            const SizedBox(width: AppSpacing.xs),
          if (showChevron)
            Icon(
              Icons.chevron_right_rounded,
              size: AppSizing.size20,
              color: colorScheme.onSurface.withValues(alpha: 0.54),
            ),
        ],
      );
    }

    return AppListTile(
      onTap: onTap,
      minHeight: AppSizing.size56,
      leading: Container(
        width: AppSizing.size36,
        height: AppSizing.size36,
        decoration: BoxDecoration(
          color: colorScheme.primary.withValues(alpha: 0.11),
          borderRadius: BorderRadius.circular(AppRadius.artwork),
        ),
        child: Icon(icon, size: AppSizing.size19, color: colorScheme.primary),
      ),
      title: title,
      subtitle: hasSubtitle ? subtitle : null,
      trailing: resolvedTrailing,
    );
  }
}
