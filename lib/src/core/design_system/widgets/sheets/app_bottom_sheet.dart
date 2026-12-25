import 'package:material_ui/material_ui.dart';
import 'package:meloplay/src/core/design_system/theme/design_tokens.dart';

/// Displays a consistent Material 3 modal bottom sheet with a drag handle,
/// optional title/subtitle header, and safe-area padding.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
  String? subtitle,
  Widget? trailing,
  bool isScrollControlled = true,
  bool scrollContent = true,
  EdgeInsetsGeometry contentPadding = const EdgeInsets.fromLTRB(
    AppSpacing.md,
    AppSpacing.smLg,
    AppSpacing.md,
    AppSpacing.md,
  ),
}) {
  final colorScheme = Theme.of(context).colorScheme;
  final isDark = Theme.of(context).brightness == Brightness.dark;

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: false,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      maxWidth: 640,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: AppSizing.size32,
                  height: AppSizing.sheetHandleHeight,
                  margin: const EdgeInsets.only(
                    top: AppSpacing.smLg,
                    bottom: AppSpacing.xsSm,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.onSurface.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(AppRadius.xs),
                  ),
                ),
              ),
              if (title != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.mdLg,
                    AppSpacing.xxs,
                    AppSpacing.smMd,
                    AppSpacing.smLg,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppSizing.font18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: AppSpacing.hairlinePlus),
                              Text(
                                subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppSizing.font12,
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.6,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      ?trailing,
                    ],
                  ),
                ),
                Divider(
                  height: AppSizing.strokeThin,
                  thickness: 0.6,
                  color: colorScheme.outlineVariant.withValues(
                    alpha: isDark ? 0.2 : 0.45,
                  ),
                ),
              ],
              Flexible(
                child: scrollContent
                    ? SingleChildScrollView(
                        padding: contentPadding,
                        child: builder(sheetContext),
                      )
                    : Padding(
                        padding: contentPadding,
                        child: builder(sheetContext),
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
